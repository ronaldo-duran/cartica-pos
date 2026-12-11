import 'dart:async';

/// Vuelta de sincronizacion en segundo plano: al arrancar y cada minuto
/// (RF-002-07). Nunca bloquea la venta.
class SyncLoop {
  SyncLoop(this._tick, {this.every = const Duration(minutes: 1)});

  final Future<void> Function() _tick;
  final Duration every;
  Timer? _timer;
  bool _running = false;

  void start() {
    _timer ??= Timer.periodic(every, (_) => unawaited(runOnce()));
    unawaited(runOnce());
  }

  /// Una vuelta. Si la anterior sigue corriendo, no se encima.
  Future<void> runOnce() async {
    if (_running) {
      return;
    }
    _running = true;
    try {
      await _tick();
    } on Object {
      // Ningun error de sincronizacion puede tumbar la caja.
    } finally {
      _running = false;
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
