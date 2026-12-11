/// Compara versiones `1.2.3`. Negativo si [a] es menor, 0 si son iguales.
/// Lo que no sea numero cuenta como 0, para no romper con un valor raro.
int compareVersions(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0,
  ];
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < 3; i++) {
    final left = i < x.length ? x[i] : 0;
    final right = i < y.length ? y[i] : 0;
    if (left != right) {
      return left.compareTo(right);
    }
  }
  return 0;
}
