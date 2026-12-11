import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/linking/link_service.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late LocalStore store;
  late MemoryTokenStore tokens;
  late FakeCloud cloud;
  late LinkService service;

  setUp(() {
    db = memoryDatabase();
    store = LocalStore(db);
    tokens = MemoryTokenStore();
    cloud = FakeCloud();
    service = LinkService(
      api: ApiClient(baseUrl: 'https://nube.test', httpClient: cloud.client),
      tokens: tokens,
      store: store,
      appVersion: '0.1.0',
      platform: 'windows',
      deviceName: 'PC-CAJA',
      clock: () => DateTime.utc(2026, 12, 11),
    );
  });

  tearDown(() => db.close());

  Future<void> addPendingEvent() => db
      .into(db.outbox)
      .insert(
        OutboxCompanion.insert(
          ulid: '01B',
          type: 'sale.created',
          schemaVersion: 1,
          payload: '{}',
          createdAt: DateTime.utc(2026),
        ),
      );

  test('vincula: guarda el token aparte y la copia del comercio', () async {
    cloud.on('/api/v1/registers/link', 201, bootstrapJson(withToken: true));

    await service.link('  abcd2345 ');

    expect(tokens.token, startsWith('crt_'));
    expect(await store.linkState(), LinkState.linked);
    expect((await store.activeStaff()).single.name, 'Ana');
    expect(cloud.requests.single.body, contains('"code":"abcd2345"'));
    expect(cloud.requests.single.body, contains('"platform":"windows"'));
  });

  test('si la nube rechaza el codigo no guarda nada', () async {
    cloud.on('/api/v1/registers/link', 422, {
      'message': 'x',
      'errors': {
        'code': ['vencido'],
      },
    });

    await expectLater(service.link('X'), throwsA(isA<ApiValidation>()));
    expect(tokens.token, isNull);
    expect(await store.linkState(), LinkState.unlinked);
  });

  test('refresca la copia con el token', () async {
    tokens.token = 'crt_t';
    cloud.on('/api/v1/bootstrap', 200, bootstrapJson());

    expect(await service.refresh(), LinkState.linked);
    expect(cloud.requests.single.headers['Authorization'], 'Bearer crt_t');
  });

  test('caja revocada: lo anota y conserva lo pendiente (CA-001-04)', () async {
    tokens.token = 'crt_t';
    await store.setLinkState(LinkState.linked);
    await addPendingEvent();
    cloud.on('/api/v1/bootstrap', 401, {'error': 'register_revoked'});

    expect(await service.refresh(), LinkState.revoked);
    expect(await store.linkState(), LinkState.revoked);
    expect(await store.pendingEvents(), 1);
  });

  test('token desconocido tambien pide vincular de nuevo', () async {
    tokens.token = 'crt_t';
    cloud.on('/api/v1/bootstrap', 401, {'error': 'unauthenticated'});

    expect(await service.refresh(), LinkState.revoked);
  });

  test('sin red sigue como estaba', () async {
    tokens.token = 'crt_t';
    await store.setLinkState(LinkState.linked);
    cloud.offline = true;

    expect(await service.refresh(), LinkState.linked);
  });

  test('sin token queda sin vincular', () async {
    expect(await service.refresh(), LinkState.unlinked);
  });

  test('vincular de nuevo despues de revocada conserva lo pendiente', () async {
    await addPendingEvent();
    await store.setLinkState(LinkState.revoked);
    cloud.on('/api/v1/registers/link', 201, bootstrapJson(withToken: true));

    await service.link('NUEVO123');

    expect(await store.linkState(), LinkState.linked);
    expect(await store.pendingEvents(), 1);
  });
}
