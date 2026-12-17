import 'package:flutter_test/flutter_test.dart';

import 'package:energia_comunitaria/config.dart';

void main() {
  test('limite de alerta é positivo e coerente com chuveiro elétrico', () {
    expect(limiteAlertaW, greaterThan(1000));
  });
}
