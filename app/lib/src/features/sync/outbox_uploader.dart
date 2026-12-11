import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../data/api/api_client.dart';
import '../../data/db/database.dart';
import '../../data/secure/token_store.dart';

/// Cuantos eventos subieron y cuantos quedaron en cuarentena en una vuelta.
class UploadReport {
  const UploadReport({required this.sent, required this.rejected});

  final int sent;
  final int rejected;
}

/// Sube la bandeja de salida en orden y por lotes (RF-004-03).
///
/// - `accepted` y `duplicate` quedan como enviados: reenviar es seguro
///   porque la nube reconoce el ULID (RF-004-04).
/// - `rejected` queda en cuarentena con el motivo y no se reintenta
///   (RF-004-06).
/// - Un error de red o de la nube corta la vuelta sin tocar nada: el lote se
///   reenvia completo en la siguiente.
class OutboxUploader {
  OutboxUploader({
    required this.api,
    required this.tokens,
    required this._db,
    this.clock = systemClock,
    this.batchSize = 100,
    this.keepSent = const Duration(days: 30),
  });

  final ApiClient api;
  final TokenStore tokens;
  final AppDatabase _db;
  final Clock clock;
  final int batchSize;

  /// Cuanto se guarda lo ya enviado antes de borrarlo de la caja.
  final Duration keepSent;

  Future<UploadReport> uploadAll() async {
    final token = await tokens.read();
    if (token == null) {
      throw const ApiUnauthenticated();
    }

    var sent = 0;
    var rejected = 0;
    while (true) {
      final batch = await _nextBatch();
      if (batch.isEmpty) {
        break;
      }
      final upload = await api.uploadEvents(
        token,
        sentAt: clock(),
        events: [for (final row in batch) _toEvent(row)],
      );

      final byId = {for (final r in upload.results) r.id: r};
      var progressed = 0;
      final now = clock();
      await _db.transaction(() async {
        for (final row in batch) {
          final result = byId[row.ulid];
          if (result == null) {
            continue;
          }
          progressed++;
          final update = _db.update(_db.outbox)
            ..where((o) => o.ulid.equals(row.ulid));
          if (result.status == EventStatus.rejected) {
            rejected++;
            await update.write(
              OutboxCompanion(
                rejectedReason: Value(result.error ?? 'rejected'),
              ),
            );
          } else {
            sent++;
            await update.write(OutboxCompanion(sentAt: Value(now)));
          }
        }
      });
      if (progressed == 0) {
        // La nube no respondio por ninguno: no se insiste en esta vuelta.
        break;
      }
    }

    await (_db.delete(_db.outbox)..where(
          (o) => o.sentAt.isSmallerThanValue(clock().subtract(keepSent)),
        ))
        .go();

    return UploadReport(sent: sent, rejected: rejected);
  }

  Future<List<OutboxData>> _nextBatch() =>
      (_db.select(_db.outbox)
            ..where((o) => o.sentAt.isNull() & o.rejectedReason.isNull())
            ..orderBy([(o) => OrderingTerm.asc(o.ulid)])
            ..limit(batchSize))
          .get();

  OutgoingEvent _toEvent(OutboxData row) => OutgoingEvent(
    id: row.ulid,
    type: row.type,
    schemaVersion: row.schemaVersion,
    occurredAt: row.createdAt,
    staffId: row.staffId,
    payload: (jsonDecode(row.payload) as Map).cast<String, Object?>(),
  );
}
