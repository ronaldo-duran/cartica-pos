import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/ui/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late MemoryTokenStore tokens;
  late FakeCloud cloud;

  setUp(() {
    db = memoryDatabase();
    tokens = MemoryTokenStore();
    cloud = FakeCloud();
  });

  tearDown(() => db.close());

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(tokens),
          httpClientProvider.overrideWithValue(cloud.client),
        ],
        child: const CarticaPosApp(),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Future<void> typePin(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.tap(find.byKey(Key('pin-$d')));
    }
    await tester.tap(find.byKey(const Key('pin-ok')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  testWidgets('vincula, entra con PIN y sale (punta a punta)', (tester) async {
    cloud.on('/api/v1/registers/link', 201, bootstrapJson(withToken: true));
    await start(tester);

    expect(find.text('Vincular caja'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('link-code')), 'ABCD2345');
    await tester.tap(find.byKey(const Key('link-submit')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(find.text('Escribe tu PIN'), findsOneWidget);
    expect(find.text('Caja principal (C1)'), findsOneWidget);

    await typePin(tester, '1111');
    expect(find.text('Hola, Ana. La caja esta lista.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sign-out')));
    await tester.pumpAndSettle();
    expect(find.text('Escribe tu PIN'), findsOneWidget);
  });

  testWidgets('muestra el error del codigo', (tester) async {
    cloud.on('/api/v1/registers/link', 422, {
      'message': 'x',
      'errors': {
        'code': ['El codigo no es valido o ya vencio.'],
      },
    });
    await start(tester);

    await tester.enterText(find.byKey(const Key('link-code')), 'MALO');
    await tester.tap(find.byKey(const Key('link-submit')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(find.text('El codigo no es valido o ya vencio.'), findsOneWidget);
  });

  testWidgets('sin red avisa que vincular necesita internet', (tester) async {
    cloud.offline = true;
    await start(tester);

    await tester.enterText(find.byKey(const Key('link-code')), 'ABCD2345');
    await tester.tap(find.byKey(const Key('link-submit')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(find.textContaining('necesitas internet'), findsOneWidget);
  });

  testWidgets('entra con PIN sin internet y avisa del PIN errado', (
    tester,
  ) async {
    final store = LocalStore(db);
    await tester.runAsync(() async {
      await store.saveBootstrap(
        BootstrapDto.fromJson(bootstrapJson()),
        now: DateTime.utc(2026),
      );
      await store.setLinkState(LinkState.linked);
    });
    tokens.token = 'crt_t';
    cloud.offline = true;
    await start(tester);

    await typePin(tester, '9999');
    expect(find.text('PIN incorrecto. Te quedan 4 intentos.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pin-9')));
    await tester.tap(find.byKey(const Key('pin-back')));
    await typePin(tester, '1111');
    expect(find.byKey(const Key('welcome')), findsOneWidget);
  });

  testWidgets('la caja revocada lo dice y cuenta lo pendiente', (tester) async {
    await tester.runAsync(() async {
      await LocalStore(db).setLinkState(LinkState.revoked);
      await db
          .into(db.outbox)
          .insert(
            OutboxCompanion.insert(
              ulid: '01C',
              type: 'sale.created',
              schemaVersion: 1,
              payload: '{}',
              createdAt: DateTime.utc(2026),
            ),
          );
    });
    await start(tester);

    expect(find.byKey(const Key('revoked-message')), findsOneWidget);
    expect(find.textContaining('1 pendientes se conservan'), findsOneWidget);
  });
}
