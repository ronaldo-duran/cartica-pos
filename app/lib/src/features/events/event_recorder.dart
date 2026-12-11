import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../core/clock.dart';
import '../../core/ulid.dart';

import '../../data/db/database.dart';

/// Escribe eventos en la bandeja de salida (ADR 0002, RF-004-02).
///
/// Se llama dentro de la misma transaccion que el cambio local que el evento
/// representa, para que nunca quede uno sin el otro.
class EventRecorder {
  EventRecorder(this._db, {UlidGenerator? ulids, this.clock = systemClock})
    : _ulids = ulids ?? UlidGenerator();

  final AppDatabase _db;
  final UlidGenerator _ulids;
  final Clock clock;

  Future<String> record({
    required String type,
    required Map<String, Object?> payload,
    String? staffId,
    int schemaVersion = 1,
  }) async {
    final id = _ulids.next();
    await _db
        .into(_db.outbox)
        .insert(
          OutboxCompanion.insert(
            ulid: id,
            type: type,
            schemaVersion: schemaVersion,
            payload: jsonEncode(payload),
            createdAt: clock(),
            staffId: Value(staffId),
          ),
        );
    return id;
  }
}
