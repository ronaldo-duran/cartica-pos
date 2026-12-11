import 'package:cartica_pos/src/data/api/api_client.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/menu/menu_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late FakeCloud cloud;
  late MemoryTokenStore tokens;
  late MenuRepository repo;
  late MenuSync sync;

  setUp(() {
    db = memoryDatabase();
    cloud = FakeCloud();
    tokens = MemoryTokenStore()..token = 'crt_t';
    repo = MenuRepository(db, EventRecorder(db));
    sync = MenuSync(
      api: ApiClient(baseUrl: 'https://nube.test', httpClient: cloud.client),
      tokens: tokens,
      menu: repo,
    );
  });

  tearDown(() => db.close());

  test('pide desde su version y aplica la nueva', () async {
    cloud.on('/api/v1/menu', 200, contractExample('menu'));

    expect(await sync.sync(), isTrue);
    expect(cloud.requests.single.url.queryParameters['since'], '-1');
    expect(await repo.version(), 12);

    cloud.on('/api/v1/menu', 200, contractExample('menu-unchanged'));
    expect(await sync.sync(), isFalse);
    expect(cloud.requests.last.url.queryParameters['since'], '12');
  });

  test('sin red o sin token no hace nada', () async {
    cloud.offline = true;
    expect(await sync.sync(), isFalse);

    tokens.token = null;
    expect(await sync.sync(), isFalse);
  });

  test('deja subir la revocacion', () async {
    cloud.on('/api/v1/menu', 401, {'error': 'register_revoked'});
    await expectLater(sync.sync(), throwsA(isA<ApiRegisterRevoked>()));
  });
}
