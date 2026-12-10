import 'package:cartica_pos/src/money/cop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatCop', () {
    test('pone punto de miles', () {
      expect(formatCop(12500), r'$ 12.500');
      expect(formatCop(1250000), r'$ 1.250.000');
    });

    test('no pone punto en cifras de tres digitos o menos', () {
      expect(formatCop(0), r'$ 0');
      expect(formatCop(999), r'$ 999');
    });

    test('muestra el signo en valores negativos', () {
      expect(formatCop(-2000), r'-$ 2.000');
    });
  });
}
