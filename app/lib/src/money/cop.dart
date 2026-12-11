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

/// Lee lo que escribe el cajero: `12.500`, `$ 12500` o `12500` -> `12500`.
/// Devuelve null si no es un valor en pesos enteros.
int? parseCop(String text) {
  final clean = text.replaceAll(RegExp(r'[\s.$]'), '');
  if (clean.isEmpty || !RegExp(r'^\d{1,12}$').hasMatch(clean)) {
    return null;
  }
  return int.parse(clean);
}
