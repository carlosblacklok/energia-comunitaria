/// Uma leitura do medidor de energia.
class Leitura {
  final double potenciaW, correnteA, tensaoV;
  final DateTime ts;
  const Leitura(this.potenciaW, this.correnteA, this.tensaoV, this.ts);
}

/// Cenários do modo demonstração (os mesmos do simulador da API).
enum Cenario { normal, pico, noturno, vazamento }

extension CenarioInfo on Cenario {
  String get nome => switch (this) {
        Cenario.normal => 'Normal',
        Cenario.pico => 'Pico',
        Cenario.noturno => 'Noturno',
        Cenario.vazamento => 'Vazamento',
      };

  String get descricao => switch (this) {
        Cenario.normal => 'Geladeira, TV e luzes ligadas.',
        Cenario.pico => 'Chuveiro elétrico sendo ligado.',
        Cenario.noturno => 'Apenas a geladeira ligada.',
        Cenario.vazamento => 'Consumo subindo sem parar.',
      };
}
