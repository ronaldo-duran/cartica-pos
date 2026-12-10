/// Dinero en pesos colombianos enteros, nunca `double` (constitucion,
/// gobernanza).
///
/// Formatea con punto de miles y el signo pesos: `12500` -> `$ 12.500`.
String formatCop(int pesos) {
  final negative = pesos < 0;
  final digits = pesos.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) {
      buffer.write('.');
    }
  }

  return '${negative ? '-' : ''}\$ $buffer';
}
