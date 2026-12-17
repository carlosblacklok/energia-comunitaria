/*
 * Medidor de consumo - ESP32 + sensor de corrente ACS712 (20A)
 * Publica leituras via MQTT em: energia/<DEVICE_ID>/leitura
 * Bibliotecas (Gerenciador de Bibliotecas da Arduino IDE): PubSubClient
 *
 * ATENÇÃO: o ACS712 alimenta em 5 V e sua saída pode chegar a 5 V; o ADC do
 * ESP32 aceita no máximo 3,3 V. Use divisor resistivo (ex.: 10k + 20k) na saída.
 * Trabalhar com rede elétrica é perigoso: use bobina/sensor isolado e
 * peça apoio de quem tenha experiência.
 */
#include <WiFi.h>
#include <PubSubClient.h>
#include <math.h>

// ---- Configuração ----
const char* WIFI_SSID   = "SUA_REDE";
const char* WIFI_SENHA  = "SUA_SENHA";
const char* MQTT_HOST   = "broker.hivemq.com";   // troque por broker próprio
const uint16_t MQTT_PORTA = 1883;
const char* DEVICE_ID   = "esp32-001";

const int   PINO_SENSOR = 34;      // ADC1 (entrada somente)
const float TENSAO_REDE = 127.0;   // Limeira/SP: 127 V (ajuste se for 220 V)
const float SENSIBILIDADE_V_POR_A = 0.100 * (20.0 / 30.0); // 100 mV/A após divisor 2/3
const int   AMOSTRAS    = 1000;
const unsigned long INTERVALO_MS = 5000;

WiFiClient wifi;
PubSubClient mqtt(wifi);
float offsetV = 0;                 // tensão de repouso do sensor (corrente zero)
unsigned long ultimoEnvio = 0;

float lerVoltsADC() {
  return analogReadMilliVolts(PINO_SENSOR) / 1000.0;
}

void calibrar() {                  // execute com NENHUMA carga ligada ao sensor
  double soma = 0;
  for (int i = 0; i < 2000; i++) { soma += lerVoltsADC(); delayMicroseconds(200); }
  offsetV = soma / 2000.0;
  Serial.printf("Offset calibrado: %.3f V\n", offsetV);
}

float medirIrms() {
  double somaQuad = 0;
  for (int i = 0; i < AMOSTRAS; i++) {
    float v = lerVoltsADC() - offsetV;
    somaQuad += v * v;
    delayMicroseconds(200);        // 1000 amostras ~ 12 ciclos de 60 Hz
  }
  float vrms = sqrt(somaQuad / AMOSTRAS);
  float irms = vrms / SENSIBILIDADE_V_POR_A;
  return irms < 0.08 ? 0.0 : irms; // zona morta (ruído)
}

void conectaWifi() {
  if (WiFi.status() == WL_CONNECTED) return;
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_SENHA);
  Serial.print("Conectando ao Wi-Fi");
  while (WiFi.status() != WL_CONNECTED) { delay(500); Serial.print("."); }
  Serial.println(" ok");
}

void conectaMqtt() {
  while (!mqtt.connected()) {
    String cid = String("energia-") + DEVICE_ID;
    if (!mqtt.connect(cid.c_str())) { delay(2000); }
  }
}

void setup() {
  Serial.begin(115200);
  analogReadResolution(12);
  analogSetPinAttenuation(PINO_SENSOR, ADC_11db);
  calibrar();
  conectaWifi();
  mqtt.setServer(MQTT_HOST, MQTT_PORTA);
}

void loop() {
  conectaWifi();
  conectaMqtt();
  mqtt.loop();

  if (millis() - ultimoEnvio >= INTERVALO_MS) {
    ultimoEnvio = millis();
    float corrente = medirIrms();
    float potencia = corrente * TENSAO_REDE;   // potência aparente (VA ~ W)

    char topico[64], msg[160];
    snprintf(topico, sizeof(topico), "energia/%s/leitura", DEVICE_ID);
    snprintf(msg, sizeof(msg),
             "{\"potenciaW\":%.1f,\"correnteA\":%.3f,\"tensaoV\":%.1f}",
             potencia, corrente, TENSAO_REDE);
    mqtt.publish(topico, msg);
    Serial.println(msg);
  }
}
