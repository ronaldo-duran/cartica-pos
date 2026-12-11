import 'dart:convert';

import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/sync/outbox_uploader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers.dart';

/// Nube falsa que guarda cada ULID una sola vez, como la real (RF-004-04).
class IdempotentCloud {
  final stored = <String>[];
  final rejectTypes = <String>{};
  final batches = <List<String>>[];

  /// Falla en la peticion numero N (contando desde 1).
  int? failBeforeSaving;
  int? loseResponseAfterSaving;
  int _calls = 0;

  http.Client get client => MockClient((request) async {
    _calls++;
    if (_calls == failBeforeSaving) {
      throw http.ClientException('se cayo la red al mandar');
    }
    expect(request.headers['X-App-Version'], '1.2.3');
    final body = jsonDecode(request.body) as Map<String, Object?>;
    final events = (body['events']! as List<Object?>)
        .cast<Map<String, Object?>>();
    batches.add([for (final e in events) e['id']! as String]);
    final results = <Map<String, Object?>>[];
    for (final event in events) {
      final id = event['id']! as String;
      if (rejectTypes.contains(event['type'])) {
        results.add({'id': id, 'status': 'rejected', 'error': 'unknown_type'});
      } else if (stored.contains(id)) {
        results.add({'id': id, 'status': 'duplicate'});
      } else {
        stored.add(id);
        results.add({'id': id, 'status': 'accepted'});
      }
    }
    if (_calls == loseResponseAfterSaving) {
      throw http.ClientException('se cayo la red al responder');
    }
    return http.Response(
      jsonEncode({'server_time': '2026-12-11T15:30:00Z', 'results': results}),
      200,
    );
  });
}

void main() {
  late AppDatabase db;
  late IdempotentCloud cloud;
  late EventRecorder recorder;
  var now = DateTime.utc(2026, 12, 11, 15);

  OutboxUploader uploader({int batchSize = 100}) => OutboxUploader(
    api: ApiClient(
      baseUrl: 'https://nube.test',
      httpClient: cloud.client,
      appVersion: '1.2.3',
    ),
    tokens: MemoryTokenStore()..token = 'crt_t',
    db: db,
    clock: () => now,
    batchSize: batchSize,
  );

  Future<List<String>> record(int count, {String type = 'x.happened'}) async =>
      [
        for (var i = 0; i < count; i++)
          await recorder.record(type: type, payload: {'n': i}),
      ];

  setUp(() {
    db = memoryDatabase();
    cloud = IdempotentCloud();
    now = DateTime.utc(2026, 12, 11, 15);
    recorder = EventRecorder(db, clock: () => now);
  });

  tearDown(() => db.close());

  test('sube en orden y por lotes de hasta 100 (CA-004-02)', () async {
    final ids = await record(250);

    final report = await uploader().uploadAll();

    expect(report.sent, 250);
    expect(cloud.stored, ids);
    expect(cloud.batches.map((b) => b.length), [100, 100, 50]);
    final pending = await (db.select(
      db.outbox,
    )..where((o) => o.sentAt.isNull())).get();
    expect(pending, isEmpty);
  });

  test('manda el evento con la forma del contrato', () async {
    final id = await recorder.record(
      type: 'product.availability_changed',
      payload: {'product_id': 'p', 'is_sold_out': true},
      staffId: 's',
    );
    final requests = <http.Request>[];
    final api = ApiClient(
      baseUrl: 'https://nube.test',
      httpClient: MockClient((r) async {
        requests.add(r);
        return http.Response(
          jsonEncode({
            'server_time': '2026-12-11T15:30:00Z',
            'results': [
              {'id': id, 'status': 'accepted'},
            ],
          }),
          200,
        );
      }),
    );
    await OutboxUploader(
      api: api,
      tokens: MemoryTokenStore()..token = 'crt_t',
      db: db,
      clock: () => now,
    ).uploadAll();

    final body = jsonDecode(requests.single.body) as Map<String, Object?>;
    final example = contractExample('events-request');
    expect(body.keys.toSet(), example.keys.toSet());
    final event =
        (body['events']! as List<Object?>).single! as Map<String, Object?>;
    final exampleEvent =
        (example['events']! as List<Object?>).single! as Map<String, Object?>;
    expect(event.keys.toSet(), exampleEvent.keys.toSet());
    expect(event['staff_id'], 's');
    expect(event['occurred_at'], '2026-12-11T15:00:00.000Z');
    expect(requests.single.headers['Authorization'], 'Bearer crt_t');
  });

  test(
    'deja en cuarentena el rechazado y sigue con los demas (CA-004-03)',
    () async {
      final good = await record(2);
      final bad = await record(1, type: 'raro');
      final more = await record(1);
      cloud.rejectTypes.add('raro');

      final report = await uploader().uploadAll();

      expect(report.sent, 3);
      expect(report.rejected, 1);
      expect(cloud.stored, [...good, ...more]);
      final row = await (db.select(
        db.outbox,
      )..where((o) => o.ulid.equals(bad.single))).getSingle();
      expect(row.rejectedReason, 'unknown_type');
      expect(row.sentAt, isNull);

      // No se reintenta.
      cloud.batches.clear();
      await uploader().uploadAll();
      expect(cloud.batches, isEmpty);
    },
  );

  test('ningun corte de red pierde ni duplica eventos (RNF-004-01)', () async {
    for (var cut = 1; cut <= 3; cut++) {
      for (final lose in [true, false]) {
        await db.delete(db.outbox).go();
        cloud = IdempotentCloud();
        final ids = await record(230);
        if (lose) {
          cloud.loseResponseAfterSaving = cut;
        } else {
          cloud.failBeforeSaving = cut;
        }

        await expectLater(uploader().uploadAll(), throwsA(isA<ApiOffline>()));
        await uploader().uploadAll();

        expect(
          cloud.stored,
          ids,
          reason: 'corte $cut, respuesta perdida $lose',
        );
        final pending = await (db.select(
          db.outbox,
        )..where((o) => o.sentAt.isNull())).get();
        expect(pending, isEmpty);
      }
    }
  });

  test('borra lo enviado despues de 30 dias, nunca lo pendiente', () async {
    await record(1);
    await uploader().uploadAll();
    final pending = await record(1);

    now = now.add(const Duration(days: 31));
    cloud = IdempotentCloud()..failBeforeSaving = 1;
    await expectLater(uploader().uploadAll(), throwsA(isA<ApiOffline>()));
    expect((await db.select(db.outbox).get()).length, 2);

    cloud = IdempotentCloud();
    await uploader().uploadAll();
    final rows = await db.select(db.outbox).get();
    expect(rows.single.ulid, pending.single);
  });

  test('para si la nube no responde por ningun evento', () async {
    await record(3);
    final api = ApiClient(
      baseUrl: 'https://nube.test',
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'server_time': '2026-12-11T15:30:00Z',
            'results': <Object>[],
          }),
          200,
        ),
      ),
    );
    final report = await OutboxUploader(
      api: api,
      tokens: MemoryTokenStore()..token = 'crt_t',
      db: db,
    ).uploadAll();

    expect(report.sent, 0);
  });

  test('sin token no sube', () async {
    await record(1);
    await expectLater(
      OutboxUploader(
        api: ApiClient(baseUrl: 'https://nube.test', httpClient: cloud.client),
        tokens: MemoryTokenStore(),
        db: db,
      ).uploadAll(),
      throwsA(isA<ApiUnauthenticated>()),
    );
  });

  test('sin pendientes no llama a la nube', () async {
    final report = await uploader().uploadAll();
    expect(report.sent, 0);
    expect(cloud.batches, isEmpty);
  });
}
