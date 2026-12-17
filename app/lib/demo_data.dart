import 'dart:async';
import 'dart:math';

import 'models.dart';

/// Gera leituras simuladas dentro do próprio app (sem API, sem MQTT e sem
/// login), para demonstrar o painel em qualquer celular ou navegador.
class DemoSimulator {
  static const double tarifaKwh = 0.95;
  static const double tensao = 127;
  static const int passoSegundos = 5; // tempo simulado a cada leitura

  final _rnd = Random();
  final _ctrl = StreamController<List<Leitura>>.broadcast();
  final List<Leitura> _leituras = [];
  Cenario _cenario;
  int _t = 0;
  double _kwh = 0;
  double _pico = 0;
  Timer? _timer;

  DemoSimulator(this._cenario) {
    _reiniciar();
    // Uma leitura por segundo na tela (cada uma representa 5 s simulados).
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Cenario get cenario => _cenario;
  List<Leitura> get leituras => List.unmodifiable(_leituras);
  Stream<List<Leitura>> get stream => _ctrl.stream;
  double get kwhHoje => _kwh;
  double get custoHoje => _kwh * tarifaKwh;
  double get picoW => _pico;

  void mudarCenario(Cenario c) {
    _cenario = c;
    _reiniciar();
    if (!_ctrl.isClosed) _ctrl.add(leituras);
  }

  void _reiniciar() {
    _leituras.clear();
    _t = 0;
    _kwh = 0;
    _pico = 0;
    for (var i = 0; i < 40; i++) {
      _adicionar();
    }
  }

  double _entre(double a, double b) => a + _rnd.nextDouble() * (b - a);

  double _potencia(int t) {
    switch (_cenario) {
      case Cenario.normal:
        return _entre(250, 600);
      case Cenario.pico:
        return (t % 120 < 40) ? _entre(4200, 5200) : _entre(300, 700);
      case Cenario.noturno:
        return _entre(60, 130);
      case Cenario.vazamento:
        return min(800 + t * 12 + _entre(-20, 20), 6000.0);
    }
  }

  void _adicionar() {
    final p = max(0.0, _potencia(_t));
    _leituras.add(Leitura(
      double.parse(p.toStringAsFixed(1)),
      p / tensao,
      tensao,
      DateTime.now(),
    ));
    if (_leituras.length > 40) _leituras.removeAt(0);
    _kwh += p * passoSegundos / 3600 / 1000;
    if (p > _pico) _pico = p;
    _t += passoSegundos;
  }

  void _tick() {
    _adicionar();
    if (!_ctrl.isClosed) _ctrl.add(leituras);
  }

  void dispose() {
    _timer?.cancel();
    _ctrl.close();
  }
}
