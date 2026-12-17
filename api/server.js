require('dotenv').config();
const express = require('express');
const mqtt = require('mqtt');
const admin = require('firebase-admin');
const { calcularResumo, validarLeitura, inicioDoDiaBR } = require('./calculo');

admin.initializeApp({ credential: admin.credential.applicationDefault() });
const db = admin.firestore();

const PORT = process.env.PORT || 3000;
const API_KEY = process.env.API_KEY;
const TARIFA = parseFloat(process.env.TARIFA_KWH || '0.95');
const MQTT_URL = process.env.MQTT_URL || 'mqtt://broker.hivemq.com:1883';

async function salvarLeitura(deviceId, dados) {
  const ok = validarLeitura(dados);
  if (!ok) throw new Error('leitura inválida');
  await db.collection('dispositivos').doc(deviceId).collection('leituras').add({
    ...ok,
    ts: admin.firestore.Timestamp.now(),
  });
}

// ---- MQTT: dispositivos IoT -> Firestore ----
const cliente = mqtt.connect(MQTT_URL);
cliente.on('connect', () => {
  console.log('MQTT conectado:', MQTT_URL);
  cliente.subscribe('energia/+/leitura');
});
cliente.on('message', async (topico, payload) => {
  try {
    const deviceId = topico.split('/')[1];
    await salvarLeitura(deviceId, JSON.parse(payload.toString()));
  } catch (e) {
    console.warn('Mensagem descartada:', e.message);
  }
});

// ---- API REST ----
const app = express();
app.use(express.json());

// CORS: permite o app rodando no navegador (Chrome) chamar a API
app.use((req, res, next) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Headers', 'x-api-key, content-type');
  res.header('Access-Control-Allow-Methods', 'GET,POST,OPTIONS');
  if (req.method === 'OPTIONS') return res.sendStatus(204);
  next();
});

app.get('/saude', (_req, res) => res.json({ status: 'ok' }));

app.use('/api', (req, res, next) => {
  if (!API_KEY || req.header('x-api-key') !== API_KEY) {
    return res.status(401).json({ erro: 'não autorizado' });
  }
  next();
});

// Ingestão alternativa via HTTP (caso o dispositivo não use MQTT)
app.post('/api/dispositivos/:id/leituras', async (req, res) => {
  try {
    await salvarLeitura(req.params.id, req.body);
    res.status(201).json({ ok: true });
  } catch (e) {
    res.status(400).json({ erro: e.message });
  }
});

// Resumo do dia: kWh, custo estimado e pico
app.get('/api/dispositivos/:id/resumo', async (req, res) => {
  try {
    const snap = await db
      .collection('dispositivos').doc(req.params.id).collection('leituras')
      .where('ts', '>=', admin.firestore.Timestamp.fromDate(inicioDoDiaBR()))
      .orderBy('ts', 'asc')
      .get();
    const leituras = snap.docs.map((d) => ({
      potenciaW: d.data().potenciaW,
      ts: d.data().ts.toDate(),
    }));
    res.json({ dispositivo: req.params.id, tarifaKwh: TARIFA, ...calcularResumo(leituras, TARIFA) });
  } catch (e) {
    console.error(e);
    res.status(500).json({ erro: 'falha ao calcular resumo' });
  }
});

app.listen(PORT, () => console.log(`API em http://localhost:${PORT}`));
