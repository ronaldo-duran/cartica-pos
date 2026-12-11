import 'package:bcrypt/bcrypt.dart';

import '../../core/clock.dart';
import '../session/local_store.dart';

/// Resultado de un intento de PIN.
sealed class PinResult {
  const PinResult();
}

class PinAccepted extends PinResult {
  const PinAccepted(this.staff);

  final Staff staff;
}

class PinRejected extends PinResult {
  const PinRejected(this.attemptsLeft);

  final int attemptsLeft;
}

class PinLocked extends PinResult {
  const PinLocked(this.until);

  final DateTime until;
}

/// Entrada con PIN sin internet (RF-001-10) y bloqueo de 5 minutos tras 5
/// errores seguidos (RF-001-11).
///
/// El PIN identifica a la persona: es unico en el comercio. Se compara
/// contra el bcrypt de cada persona activa de la copia local. El conteo de
/// errores se guarda en la base para que reiniciar la app no lo borre.
class PinAuthenticator {
  /// [scope] separa el conteo de errores: cada celular de mesero tiene el
  /// suyo y no bloquea la caja principal (RF-011-03).
  PinAuthenticator(this._store, {this.clock = systemClock, String? scope})
    : _failuresKey = scope == null ? 'pin_failures' : 'pin_failures:$scope',
      _lockedUntilKey = scope == null
          ? 'pin_locked_until'
          : 'pin_locked_until:$scope';

  static const maxAttempts = 5;
  static const lockDuration = Duration(minutes: 5);
  final String _failuresKey;
  final String _lockedUntilKey;

  final LocalStore _store;
  final Clock clock;

  Future<DateTime?> lockedUntil() async {
    final value = await _store.readSetting(_lockedUntilKey);
    final until = value == null ? null : DateTime.tryParse(value);
    if (until == null || !until.isAfter(clock())) {
      return null;
    }
    return until;
  }

  Future<PinResult> attempt(String pin) async {
    final until = await lockedUntil();
    if (until != null) {
      return PinLocked(until);
    }

    for (final staff in await _store.activeStaff()) {
      if (_matches(pin, staff.pinHash)) {
        await _store.deleteSetting(_failuresKey);
        await _store.deleteSetting(_lockedUntilKey);
        return PinAccepted(staff);
      }
    }

    final failures =
        int.parse(await _store.readSetting(_failuresKey) ?? '0') + 1;
    if (failures >= maxAttempts) {
      final lockedUntil = clock().add(lockDuration);
      await _store.writeSetting(_lockedUntilKey, lockedUntil.toIso8601String());
      await _store.deleteSetting(_failuresKey);
      return PinLocked(lockedUntil);
    }
    await _store.writeSetting(_failuresKey, '$failures');
    return PinRejected(maxAttempts - failures);
  }

  bool _matches(String pin, String hash) {
    try {
      return BCrypt.checkpw(pin, hash);
    } on Object {
      return false;
    }
  }
}
