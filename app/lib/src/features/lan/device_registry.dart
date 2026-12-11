import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../core/ulid.dart';
import '../../data/db/database.dart';

/// Codigo para emparejar un celular, con su vencimiento (RF-011-01).
class PairingCode {
  const PairingCode(this.code, this.expiresAt, this.startedBy);

  final String code;
  final DateTime expiresAt;
  final String startedBy;
}

/// Lo que recibe un celular al emparejarse. La llave solo viaja esta vez.
class PairedCredentials {
  const PairedCredentials(this.deviceId, this.key);

  final String deviceId;
  final String key;
}

class PairingFailed implements Exception {
  const PairingFailed(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Equipos emparejados con la caja principal (RF-011-02). La llave se
/// guarda con SHA-256 y se compara en tiempo constante.
class DeviceRegistry {
  DeviceRegistry(
    this._db, {
    this.clock = systemClock,
    Random? random,
    UlidGenerator? ulids,
  }) : _random = random ?? Random.secure(),
       _ulids = ulids ?? UlidGenerator();

  static const codeLifetime = Duration(minutes: 10);
  static const maxCodeAttempts = 5;

  final AppDatabase _db;
  final Clock clock;
  final Random _random;
  final UlidGenerator _ulids;

  PairingCode? _code;
  var _wrongAttempts = 0;
  final _seen = <String, DateTime>{};

  /// El codigo vigente, si hay.
  PairingCode? get currentCode {
    final code = _code;
    if (code == null || !code.expiresAt.isAfter(clock())) {
      return null;
    }
    return code;
  }

  /// Nuevo codigo de 6 digitos; reemplaza el anterior.
  PairingCode startPairing({required String staffId}) {
    final digits = List.generate(6, (_) => _random.nextInt(10)).join();
    _wrongAttempts = 0;
    return _code = PairingCode(digits, clock().add(codeLifetime), staffId);
  }

  void cancelPairing() => _code = null;

  /// Empareja un celular. Tras 5 codigos errados el codigo deja de servir,
  /// para que no se pueda adivinar.
  Future<PairedCredentials> pair({
    required String code,
    required String name,
  }) async {
    final current = currentCode;
    if (current == null) {
      throw const PairingFailed(
        'No hay un codigo vigente: genera uno en la caja principal.',
      );
    }
    if (!_same(code.trim(), current.code)) {
      _wrongAttempts++;
      if (_wrongAttempts >= maxCodeAttempts) {
        _code = null;
      }
      throw const PairingFailed('El codigo no es el de la caja.');
    }
    _code = null;
    final cleanName = name.trim().isEmpty ? 'Celular' : name.trim();
    final key = base64Url.encode(
      List<int>.generate(32, (_) => _random.nextInt(256)),
    );
    final id = _ulids.next();
    await _db
        .into(_db.pairedDevices)
        .insert(
          PairedDevicesCompanion.insert(
            id: id,
            name: cleanName.length > 40
                ? cleanName.substring(0, 40)
                : cleanName,
            keyHash: _hash(key),
            pairedBy: current.startedBy,
            pairedAt: clock(),
          ),
        );
    return PairedCredentials(id, key);
  }

  /// Si la llave es de un equipo emparejado. Anota la ultima conexion como
  /// mucho una vez por minuto.
  Future<bool> verify(String? deviceId, String? key) async {
    if (deviceId == null || key == null) {
      return false;
    }
    final row = await (_db.select(
      _db.pairedDevices,
    )..where((d) => d.id.equals(deviceId))).getSingleOrNull();
    if (row == null || !_same(_hash(key), row.keyHash)) {
      return false;
    }
    final now = clock();
    _seen[deviceId] = now;
    final last = row.lastSeenAt;
    if (last == null || now.difference(last) > const Duration(minutes: 1)) {
      await (_db.update(_db.pairedDevices)..where((d) => d.id.equals(deviceId)))
          .write(PairedDevicesCompanion(lastSeenAt: Value(now)));
    }
    return true;
  }

  Future<List<PairedDevice>> list() => (_db.select(
    _db.pairedDevices,
  )..orderBy([(d) => OrderingTerm.asc(d.pairedAt)])).get();

  /// Quitar un equipo: su siguiente peticion se rechaza (CA-011-02).
  Future<void> remove(String deviceId) async {
    _seen.remove(deviceId);
    await (_db.delete(
      _db.pairedDevices,
    )..where((d) => d.id.equals(deviceId))).go();
  }

  /// Equipos que hablaron en los ultimos 30 segundos (RF-011-07).
  int connected() {
    final since = clock().subtract(const Duration(seconds: 30));
    return _seen.values.where((t) => t.isAfter(since)).length;
  }

  static String _hash(String key) =>
      sha256.convert(utf8.encode(key)).toString();

  static bool _same(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
