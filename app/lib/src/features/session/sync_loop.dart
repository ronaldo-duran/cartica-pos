import 'dart:async';

import '../sync/backoff.dart';

/// Vuelta de sincronizacion en segundo plano. Nunca bloquea la venta.
///
/// - Corre al arrancar y luego cada [every] (RF-002-07).
/// - Si la vuelta falla, reintenta con [Backoff] (RF-004-10).
/// - [poke] la adelanta: se llama al guardar un evento para que llegue a la
///   nube en segundos (objetivo de la spec 004).
class SyncLoop {
  SyncLoop(
    this._tick, {
    this.every = const Duration(minutes: 1),
    Backoff? backoff,
  }) : _backoff = backoff ?? Backoff();

  /// Devuelve true si la vuelta salio bien.
  final Future<bool> Function() _tick;
  final Duration every;
  final Backoff _backoff;
  Timer? _timer;
  bool _running = false;
  bool _again = false;
  bool _started = false;

  void start() {
    _started = true;
    unawaited(runOnce());
  }

  /// Una vuelta ya. Si hay una corriendo, se repite al terminar.
  void poke() {
    if (_running) {
      _again = true;
      return;
    }
    unawaited(runOnce());
  }

  Future<void> runOnce() async {
    if (_running) {
      return;
    }
    _running = true;
    _timer?.cancel();
    var ok = false;
    try {
      ok = await _tick();
    } on Object {
      // Ningun error de sincronizacion puede tumbar la caja.
    } finally {
      _running = false;
    }
    if (ok) {
      _backoff.reset();
    }
    if (_again) {
      _again = false;
      return runOnce();
    }
    _schedule(ok ? every : _backoff.fail());
  }

  void _schedule(Duration wait) {
    if (!_started) {
      return;
    }
    _timer?.cancel();
    _timer = Timer(wait, () => unawaited(runOnce()));
  }

  void stop() {
    _started = false;
    _timer?.cancel();
    _timer = null;
  }
}
