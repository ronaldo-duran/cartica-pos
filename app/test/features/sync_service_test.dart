import 'dart:io';

import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/linking/link_service.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/menu/menu_sync.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/sync/outbox_uploader.dart';
import 'package:cartica_pos/src/features/sync/sync_service.dart';
import 'package:cartica_pos/src/features/updates/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late FakeCloud cloud;
  late LocalStore store;
  late SyncService service;
  late EventRecorder recorder;
  late UpdateService updates;
  var now = DateTime.utc(2026, 12, 11, 15);

  setUp(() async {
    now = DateTime.utc(2026, 12, 11, 15);
    db = memoryDatabase();
    cloud = FakeCloud();
    store = LocalStore(db);
    final tokens = MemoryTokenStore()..token = 'crt_t';
    final api = ApiClient(
      baseUrl: 'https://nube.test',
      httpClient: cloud.client,
    );
    recorder = EventRecorder(db, clock: () => now);
    updates = UpdateService(
      api: api,
      tokens: tokens,
      db: db,
      current: '0.1.0',
      client: cloud.client,
      downloads: () async => Directory.systemTemp,
      clock: () => now,
    );
    service = SyncService(
      updates: updates,
      uploader: OutboxUploader(
        api: api,
        tokens: tokens,
        db: db,
        clock: () => now,
      ),
      link: LinkService(
        api: api,
        tokens: tokens,
        store: store,
        appVersion: '0.1.0',
        platform: 'android',
        deviceName: 'Tablet',
        clock: () => now,
      ),
      menu: MenuSync(
        api: api,
        tokens: tokens,
        menu: MenuRepository(db, recorder),
      ),
      store: store,
      clock: () => now,
    );
    await store.setLinkState(LinkState.linked);
    cloud
      ..on('/api/v1/bootstrap', 200, bootstrapJson())
      ..on('/api/v1/menu', 200, contractExample('menu-unchanged'));
  });

  tearDown(() => db.close());

  int calls(String path) =>
      cloud.requests.where((r) => r.url.path == path).length;

  test('sube, refresca y anota la hora de la ultima sincronizacion', () async {
    final id = await recorder.record(type: 'x', payload: const {});
    cloud.on('/api/v1/events', 200, {
      'server_time': '2026-12-11T15:00:00Z',
      'results': [
        {'id': id, 'status': 'accepted'},
      ],
    });

    expect(await service.run(), SyncOutcome.ok);
    expect(calls('/api/v1/events'), 1);
    expect(calls('/api/v1/bootstrap'), 1);
    expect(calls('/api/v1/menu'), 1);
    expect(await store.lastSyncAt(), now);
  });

  test('pide comercio y carta solo una vez por minuto', () async {
    await service.run();
    now = now.add(const Duration(seconds: 20));
    await service.run();
    expect(calls('/api/v1/bootstrap'), 1);

    now = now.add(const Duration(minutes: 1));
    await service.run();
    expect(calls('/api/v1/bootstrap'), 2);
    expect(await store.lastSyncAt(), now);
  });

  test('sin red no pierde nada', () async {
    await recorder.record(type: 'x', payload: const {});
    cloud.offline = true;

    expect(await service.run(), SyncOutcome.offline);
    expect(await store.pendingEvents(), 1);
    expect(await store.lastSyncAt(), isNull);
  });

  test('app desactualizada: conserva lo pendiente (RF-004-09)', () async {
    await recorder.record(type: 'x', payload: const {});
    cloud.on('/api/v1/events', 426, contractExample('error-app-outdated'));

    expect(await service.run(), SyncOutcome.outdated);
    expect(await store.pendingEvents(), 1);
  });

  test('caja revocada al subir: lo marca y conserva lo pendiente', () async {
    await recorder.record(type: 'x', payload: const {});
    cloud.on('/api/v1/events', 401, {'error': 'register_revoked'});

    expect(await service.run(), SyncOutcome.revoked);
    expect(await store.linkState(), LinkState.revoked);
    expect(await store.pendingEvents(), 1);

    expect(await service.run(), SyncOutcome.revoked);
  });

  test('token desconocido al subir cuenta como revocada', () async {
    await recorder.record(type: 'x', payload: const {});
    cloud.on('/api/v1/events', 401, {'error': 'unauthenticated'});

    expect(await service.run(), SyncOutcome.revoked);
  });

  test('revocada en bootstrap', () async {
    cloud.on('/api/v1/bootstrap', 401, {'error': 'register_revoked'});

    expect(await service.run(), SyncOutcome.revoked);
  });

  test('otro error de la nube se reintenta despues', () async {
    await recorder.record(type: 'x', payload: const {});
    cloud.on('/api/v1/events', 500, <String, Object?>{});

    expect(await service.run(), SyncOutcome.error);
    expect(await store.pendingEvents(), 1);
    expect(calls('/api/v1/menu'), 1, reason: 'la carta sigue llegando');
    expect(await store.lastSyncAt(), isNull);

    cloud.on('/api/v1/events', 422, {'message': 'x'});
    expect(await service.run(), SyncOutcome.error);
  });

  test('un error de la nube en la carta tambien se reintenta', () async {
    cloud.on('/api/v1/menu', 500, <String, Object?>{});

    expect(await service.run(), SyncOutcome.error);
  });

  test('revisa versiones con la sincronizacion completa (spec 009)', () async {
    // Sin la ruta en la nube la sincronizacion sigue bien.
    expect(await service.run(), SyncOutcome.ok);
    expect(calls('/api/v1/app-version'), 1);
    expect((await updates.status()).available, isFalse);

    cloud.on('/api/v1/app-version', 200, {
      'platform': 'android',
      'min_version': '0.2.0',
      'latest': null,
    });
    await recorder.record(type: 'x', payload: const {});
    cloud.on('/api/v1/events', 426, {
      'error': 'app_outdated',
      'min_app_version': '0.2.0',
    });
    expect(await service.run(), SyncOutcome.outdated);
    expect(calls('/api/v1/app-version'), 2);
    expect((await updates.status()).mandatory, isTrue);

    cloud.offline = true;
    expect(await service.run(), SyncOutcome.offline);
  });
}
