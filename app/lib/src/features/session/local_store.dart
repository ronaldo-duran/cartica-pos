import 'package:drift/drift.dart';

import '../../data/api/models.dart';
import '../../data/db/database.dart';

/// Estado de la vinculacion de esta caja, guardado en `settings`.
enum LinkState { unlinked, linked, revoked }

/// Persona de la caja tal como la usa la app.
class Staff {
  const Staff({
    required this.id,
    required this.name,
    required this.role,
    required this.pinHash,
  });

  final String id;
  final String name;
  final String role;
  final String pinHash;

  bool get isOwner => role == 'owner';
}

/// Datos de esta caja y su comercio, para mostrarlos.
class RegisterInfo {
  const RegisterInfo({
    required this.merchantName,
    required this.registerName,
    required this.prefix,
  });

  final String merchantName;
  final String registerName;
  final String prefix;
}

/// Lectura y escritura de la copia local del comercio (RF-001-09,
/// RF-001-10).
class LocalStore {
  LocalStore(this._db);

  static const _linkStateKey = 'link_state';
  static const _clockOffsetKey = 'clock_offset_ms';
  static const _lastSyncKey = 'last_sync_at';

  final AppDatabase _db;

  Future<LinkState> linkState() async {
    final value = await _db.readSetting(_linkStateKey);
    return LinkState.values.firstWhere(
      (s) => s.name == value,
      orElse: () => LinkState.unlinked,
    );
  }

  Future<void> setLinkState(LinkState state) =>
      _db.writeSetting(_linkStateKey, state.name);

  /// Guarda lo que manda la nube. Si cambia de comercio (vincular la caja
  /// a otro), reemplaza todo; las personas inactivas salen de la copia.
  Future<void> saveBootstrap(BootstrapDto data, {required DateTime now}) {
    return _db.transaction(() async {
      final current = await _db.select(_db.merchants).getSingleOrNull();
      if (current != null && current.id != data.merchant.id) {
        await _db.delete(_db.staffMembers).go();
      }
      await _db.delete(_db.merchants).go();
      await _db.delete(_db.registers).go();
      await _db
          .into(_db.merchants)
          .insert(
            MerchantsCompanion.insert(
              id: data.merchant.id,
              name: data.merchant.name,
              timezone: data.merchant.timezone,
            ),
          );
      await _db
          .into(_db.registers)
          .insert(
            RegistersCompanion.insert(
              id: data.register.id,
              name: data.register.name,
              prefix: data.register.prefix,
            ),
          );
      for (final s in data.staff) {
        await _db
            .into(_db.staffMembers)
            .insertOnConflictUpdate(
              StaffMembersCompanion.insert(
                id: s.id,
                name: s.name,
                role: s.role,
                pinHash: s.pinHash,
                isActive: s.isActive,
              ),
            );
      }
      final ids = data.staff.map((s) => s.id).toList();
      await (_db.delete(
        _db.staffMembers,
      )..where((t) => t.id.isNotIn(ids))).go();
      await _db.writeSetting(
        _clockOffsetKey,
        data.serverTime.difference(now).inMilliseconds.toString(),
      );
    });
  }

  Future<List<Staff>> activeStaff() async {
    final rows = await (_db.select(
      _db.staffMembers,
    )..where((t) => t.isActive.equals(true))).get();
    return rows
        .map(
          (r) =>
              Staff(id: r.id, name: r.name, role: r.role, pinHash: r.pinHash),
        )
        .toList();
  }

  Future<RegisterInfo?> registerInfo() async {
    final merchant = await _db.select(_db.merchants).getSingleOrNull();
    final register = await _db.select(_db.registers).getSingleOrNull();
    if (merchant == null || register == null) {
      return null;
    }
    return RegisterInfo(
      merchantName: merchant.name,
      registerName: register.name,
      prefix: register.prefix,
    );
  }

  /// Desfase del reloj del dispositivo frente a la nube.
  Future<Duration> clockOffset() async {
    final value = await _db.readSetting(_clockOffsetKey);
    return Duration(milliseconds: int.tryParse(value ?? '') ?? 0);
  }

  /// Eventos que aun no llegan a la nube (spec 004). Incluye los que estan
  /// en cuarentena: tampoco han llegado.
  Future<int> pendingEvents() async {
    final count = _db.outbox.ulid.count();
    final query = _db.selectOnly(_db.outbox)
      ..addColumns([count])
      ..where(_db.outbox.sentAt.isNull());
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Ventas cobradas que aun no llegan a la nube (RF-018-09).
  Future<int> pendingSales() async {
    final count = _db.outbox.ulid.count();
    final query = _db.selectOnly(_db.outbox)
      ..addColumns([count])
      ..where(
        _db.outbox.sentAt.isNull() & _db.outbox.type.equals('order.paid'),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Eventos que la nube rechazo (RF-004-06).
  Future<int> quarantinedEvents() async {
    final count = _db.outbox.ulid.count();
    final query = _db.selectOnly(_db.outbox)
      ..addColumns([count])
      ..where(_db.outbox.rejectedReason.isNotNull());
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Ultima vez que la caja hablo bien con la nube (RF-004-07).
  Future<DateTime?> lastSyncAt() async {
    final value = await _db.readSetting(_lastSyncKey);
    return value == null ? null : DateTime.tryParse(value);
  }

  Future<void> setLastSyncAt(DateTime at) =>
      _db.writeSetting(_lastSyncKey, at.toUtc().toIso8601String());

  Future<String?> readSetting(String key) => _db.readSetting(key);

  Future<void> writeSetting(String key, String value) =>
      _db.writeSetting(key, value);

  Future<void> deleteSetting(String key) => _db.deleteSetting(key);
}
