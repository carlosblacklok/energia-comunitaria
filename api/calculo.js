// Funções puras (testáveis): integra potência (W) no tempo e converte em kWh.
const DT_MAX_S = 60; // intervalos maiores = dispositivo ficou offline; não integra

function calcularResumo(leituras, tarifaKwh) {
  // leituras: [{ potenciaW, ts: Date }] em ordem crescente de tempo
  let wh = 0;
  let pico = 0;
  for (let i = 0; i < leituras.length; i++) {
    pico = Math.max(pico, leituras[i].potenciaW);
    if (i === 0) continue;
    const dt = (leituras[i].ts - leituras[i - 1].ts) / 1000;
    if (dt > 0 && dt <= DT_MAX_S) wh += (leituras[i - 1].potenciaW * dt) / 3600;
  }
  const kwh = wh / 1000;
  return {
    kwhHoje: Number(kwh.toFixed(4)),
    custoHoje: Number((kwh * tarifaKwh).toFixed(2)),
    picoW: Number(pico.toFixed(1)),
    leituras: leituras.length,
  };
}

function validarLeitura(d) {
  const p = Number(d.potenciaW), c = Number(d.correnteA), v = Number(d.tensaoV);
  if (![p, c, v].every(Number.isFinite)) return null;
  if (p < 0 || p > 20000 || c < 0 || c > 100 || v < 0 || v > 300) return null;
  return { potenciaW: p, correnteA: c, tensaoV: v };
}

// Início do dia em America/Sao_Paulo (UTC-3), retornado como Date UTC.
function inicioDoDiaBR(agora = new Date()) {
  const local = new Date(agora.getTime() - 3 * 3600e3);
  local.setUTCHours(0, 0, 0, 0);
  return new Date(local.getTime() + 3 * 3600e3);
}

module.exports = { calcularResumo, validarLeitura, inicioDoDiaBR };
