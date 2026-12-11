/// Espera entre reintentos: 1 s, 2 s, 4 s... hasta 5 minutos (RF-004-10).
class Backoff {
  Backoff({
    this.first = const Duration(seconds: 1),
    this.max = const Duration(minutes: 5),
  });

  final Duration first;
  final Duration max;
  int _failures = 0;

  /// Cuanto esperar despues de una falla mas.
  Duration fail() {
    final factor = 1 << (_failures < 20 ? _failures : 20);
    _failures++;
    final wait = first * factor;
    return wait > max ? max : wait;
  }

  void reset() => _failures = 0;

  int get failures => _failures;
}
