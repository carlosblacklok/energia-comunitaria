/// Ajuste antes de rodar. No emulador Android, o PC (localhost) é 10.0.2.2.
const String apiBase = 'http://localhost:3000';
const String apiKey = '101984';
const String deviceIdPadrao = 'esp32-001';

/// Acima desta potência (W) o app exibe alerta de consumo elevado.
const double limiteAlertaW = 3000;