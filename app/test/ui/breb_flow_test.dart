import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/breb/sms_inbox.dart';
import 'package:cartica_pos/src/features/breb/sms_reader.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/breb/breb_waiter_test.dart' show FakeInbox;
import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Cobrar por Bre-B y que el SMS del banco lo confirme (spec 014).
void main() {
  late AppDatabase db;

  const info = RegisterInfo(
    merchantName: 'Fritos',
    registerName: 'Caja 1',
    prefix: 'C1',
  );
  const owner = Staff(
    id: '01JF0000000000000000000002',
    name: 'Ana',
    role: 'owner',
    pinHash: '',
  );
  const empanada = Key('add-01JF0000000000000000000012');

  setUp(() async {
    db = memoryDatabase();
    await LocalStore(db).saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
    await MenuRepository(
      db,
      EventRecorder(db),
    ).apply(MenuDto.fromJson(contractExample('menu')));
  });
  tearDown(() => db.close());

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          httpClientProvider.overrideWithValue(
            (FakeCloud()..offline = true).client,
          ),
          smsInboxProvider.overrideWithValue(FakeInbox()),
        ],
        child: const MaterialApp(
          home: HomeScreen(staff: owner, info: info),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await settle(tester);
  }

  Future<void> tableWithEmpanada(WidgetTester tester, String table) async {
    await tap(tester, const Key('new-order'));
    await tester.tap(find.text('Mesa'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('table-label')), table);
    await tap(tester, const Key('order-create'));
    await tap(tester, empanada);
    await tap(tester, const Key('item-add'));
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

  testWidgets('el SMS confirma el cobro y el cierre lo separa (CA-014-01)', (
    tester,
  ) async {
    await show(tester);
    await tap(tester, const Key('nav-shift'));
    await tap(tester, const Key('sms-reader'));
    expect(container(tester).read(smsReaderProvider).enabled, isTrue);
    await tap(tester, const Key('nav-tables'));

    await tester.enterText(find.byKey(const Key('opening-cash')), '0');
    await tap(tester, const Key('open-shift'));
    await tableWithEmpanada(tester, '4');
    await tap(tester, const Key('order-pay'));

    await tester.enterText(find.byKey(const Key('pay-breb')), '2500');
    await settle(tester);
    // Mientras no toque el efectivo, se propone lo que falta.
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('pay-cash')))
          .controller!
          .text,
      '0',
    );
    await tap(tester, const Key('pay-confirm'));
    expect(find.byKey(const Key('breb-key')), findsOneWidget);
    expect(find.text('Llave: @asaderodeejemplo'), findsOneWidget);
    expect(find.text('Esperando el SMS del banco...'), findsOneWidget);

    final reader = container(tester).read(smsReaderProvider.notifier);
    await tester.runAsync(
      () => reader.handle(
        RawSms(
          sender: '300 123 4567',
          body: r'Recibiste $2.500',
          receivedAt: DateTime.now().toUtc(),
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Esperando el SMS del banco...'), findsOneWidget);

    await tester.runAsync(
      () => reader.handle(
        RawSms(
          sender: '85954',
          body: r'Recibiste $2.500 por Bre-B',
          receivedAt: DateTime.now().toUtc(),
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Pago confirmado por SMS'), findsOneWidget);
    await tap(tester, const Key('breb-done'));
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);

    await tap(tester, const Key('nav-shift'));
    await tap(tester, const Key('close-shift'));
    expect(find.text('Bre-B: 1 por SMS · 0 a mano'), findsOneWidget);
  });

  testWidgets(
    'confirmar a mano, cancelar y seguir desde el aviso (RF-014-04)',
    (tester) async {
      await show(tester);
      await tester.enterText(find.byKey(const Key('opening-cash')), '0');
      await tap(tester, const Key('open-shift'));
      await tableWithEmpanada(tester, '4');
      await tap(tester, const Key('order-pay'));
      await tester.enterText(find.byKey(const Key('pay-breb')), '2500');
      await settle(tester);
      await tap(tester, const Key('pay-confirm'));

      // Cancelar vuelve a la pantalla de cobro.
      await tap(tester, const Key('breb-cancel'));
      expect(find.byKey(const Key('pay-breb')), findsOneWidget);

      await tap(tester, const Key('pay-confirm'));
      // Se puede salir sin perder la espera: queda el aviso en el inicio.
      await tester.pageBack();
      await settle(tester);
      await tester.pageBack();
      await settle(tester);
      await tester.pageBack();
      await settle(tester);
      expect(
        find.text(r'C1-0001: esperando Bre-B por $ 2.500'),
        findsOneWidget,
      );
      await tester.tap(find.text('Ver'));
      await settle(tester);

      await tap(tester, const Key('breb-manual'));
      await tap(tester, const Key('breb-manual-ok'));
      expect(find.text('Pago confirmado a mano'), findsOneWidget);
      await tap(tester, const Key('breb-done'));
      expect(find.textContaining('esperando Bre-B'), findsNothing);

      await tap(tester, const Key('nav-shift'));
      await tap(tester, const Key('close-shift'));
      expect(find.text('Bre-B: 0 por SMS · 1 a mano'), findsOneWidget);
    },
  );
}
