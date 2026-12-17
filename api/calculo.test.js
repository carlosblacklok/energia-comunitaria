const test = require('node:test');
const assert = require('node:assert');
const { calcularResumo, validarLeitura } = require('./calculo');

const t0 = new Date('2026-10-30T12:00:00Z');
const em = (s) => new Date(t0.getTime() + s * 1000);

test('1000 W por 1 hora = 1 kWh (leituras a cada 30 s)', () => {
  const l = [];
  for (let s = 0; s <= 3600; s += 30) l.push({ potenciaW: 1000, ts: em(s) });
  const r = calcularResumo(l, 1);
  assert.ok(Math.abs(r.kwhHoje - 1) < 0.001);
  assert.strictEqual(r.picoW, 1000);
});

test('lacuna maior que 60 s não é integrada', () => {
  const r = calcularResumo(
    [{ potenciaW: 1000, ts: em(0) }, { potenciaW: 1000, ts: em(600) }], 1);
  assert.strictEqual(r.kwhHoje, 0);
});

test('custo usa a tarifa informada', () => {
  const l = [];
  for (let s = 0; s <= 3600; s += 30) l.push({ potenciaW: 2000, ts: em(s) });
  assert.ok(Math.abs(calcularResumo(l, 0.9).custoHoje - 1.8) < 0.01);
});

test('rejeita leituras inválidas', () => {
  assert.strictEqual(validarLeitura({ potenciaW: 'x', correnteA: 1, tensaoV: 127 }), null);
  assert.strictEqual(validarLeitura({ potenciaW: -5, correnteA: 1, tensaoV: 127 }), null);
  assert.ok(validarLeitura({ potenciaW: 500, correnteA: 3.9, tensaoV: 127 }));
});
