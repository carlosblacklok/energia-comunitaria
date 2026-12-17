// Simula o ESP32 publicando leituras MQTT para testar o sistema sem hardware.
// Uso: node simulador.js [normal|pico|noturno|vazamento] [deviceId]
require('dotenv').config();
const mqtt = require('mqtt');

const cenario = process.argv[2] || 'normal';
const deviceId = process.argv[3] || 'esp32-001';
const TENSAO = 127;
const rnd = (a, b) => a + Math.random() * (b - a);

// Cada cenário devolve a potência (W) para o instante t (segundos desde o início)
const cenarios = {
  normal:    () => rnd(250, 600),                              // geladeira, TV, luzes
  pico:      (t) => (t % 120 < 40 ? rnd(4200, 5200) : rnd(300, 700)), // chuveiro ligando
  noturno:   () => rnd(60, 130),                               // só geladeira
  vazamento: (t) => 800 + t * 6 + rnd(-20, 20),                // consumo subindo sem parar
};
if (!cenarios[cenario]) {
  console.error('Cenários:', Object.keys(cenarios).join(', '));
  process.exit(1);
}

const c = mqtt.connect(process.env.MQTT_URL || 'mqtt://broker.hivemq.com:1883');
let t = 0;
c.on('connect', () => {
  console.log(`Simulando "${cenario}" para ${deviceId} (Ctrl+C para parar)`);
  setInterval(() => {
    const p = Math.max(0, cenarios[cenario](t));
    const msg = { potenciaW: +p.toFixed(1), correnteA: +(p / TENSAO).toFixed(3), tensaoV: TENSAO };
    c.publish(`energia/${deviceId}/leitura`, JSON.stringify(msg));
    console.log(msg);
    t += 5;
  }, 5000);
});
