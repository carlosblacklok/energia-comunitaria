# Energia Comunitária – Monitoramento inteligente de consumo (IoT + Flutter)

Atividade Extensionista III – UNINTER. ODS 7, 9 e 10.

## Arquitetura

```
ESP32 + ACS712 --MQTT--> Broker --> API Node/Express --> Cloud Firestore <-- App Flutter
                                         ^  GET /api/dispositivos/:id/resumo ---------|
```

- **firmware/**: ESP32 (Arduino IDE) mede corrente, calcula potência e publica em `energia/<id>/leitura`.
- **api/**: assina o MQTT, valida e grava no Firestore; expõe REST (`/resumo`, ingestão HTTP).
- **app/**: Flutter com login (Firebase Auth), dashboard em tempo real e gráfico (fl_chart).
- **firestore.rules**: usuário lê só o dispositivo vinculado ao seu perfil.

## Como rodar

### 1. Firebase
1. Crie um projeto no console do Firebase e ative **Authentication (e-mail/senha)** e **Firestore**.
2. Cole `firestore.rules` na aba Regras do Firestore.
3. Baixe a **chave de serviço** (Configurações > Contas de serviço) e salve como `api/serviceAccountKey.json`.
4. No app: `dart pub global activate flutterfire_cli` e, dentro de `app/`, `flutterfire configure` (gera `lib/firebase_options.dart`).

### 2. API
```bash
cd api
cp .env.example .env      # defina API_KEY e TARIFA_KWH
npm install
npm test                  # testes das funções de cálculo
npm start
```

### 3. Simulador (sem hardware)
```bash
cd api
node simulador.js pico esp32-001
```
Cenários: `normal`, `pico`, `noturno`, `vazamento`.

### 4. App
```bash
cd app
flutter create .          # gera as pastas android/ios (mantém lib/ e pubspec.yaml)
flutter pub get
flutter run
```
Em `lib/config.dart` ajuste `apiBase` (emulador Android: `10.0.2.2`; celular físico: IP do PC) e `apiKey` (igual ao `.env`).
Crie uma conta no app; o perfil é vinculado ao dispositivo `esp32-001`.

### 5. ESP32 (Arduino IDE)
Instale o suporte à placa ESP32 e a biblioteca **PubSubClient**; edite Wi-Fi, broker e `DEVICE_ID` em `firmware/esp32_consumo/esp32_consumo.ino` e grave na placa.
Use o mesmo `MQTT_URL` na API. O broker público (HiveMQ) serve só para testes: troque por um broker próprio/privado e use um `DEVICE_ID` difícil de adivinhar.

## Roteiro de testes (validação por cenários)

| Cenário | Comando | Resultado esperado no app |
|---|---|---|
| Normal | `node simulador.js normal` | 250–600 W, sem alerta, gráfico estável |
| Pico (chuveiro) | `node simulador.js pico` | Salta para ~4–5 kW, alerta de consumo alto e dica de horário de pico |
| Noturno | `node simulador.js noturno` | 60–130 W, dica de consumo baixo |
| Vazamento | `node simulador.js vazamento` | Curva crescente contínua, alerta ao passar de 3000 W |
| API offline | parar `npm start` | Resumo mostra "API offline"; leituras seguem se a API estiver gravando |
| Login inválido | senha errada | Mensagem "E-mail ou senha incorretos." |
| Cálculo | `npm test` | 4 testes passando (kWh, custo, lacunas, validação) |

## Observações
- A potência é **aparente** (corrente × tensão fixa de 127 V). Para potência real seria necessário medir também a tensão e o fator de potência.
- Tarifa padrão R$ 0,95/kWh é um valor de referência: ajuste em `TARIFA_KWH` conforme a conta da distribuidora.
- Medir rede elétrica envolve risco: use sensor isolado e supervisão qualificada.
