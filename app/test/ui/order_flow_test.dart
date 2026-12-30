import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:cartica_pos/src/ui/widgets/order_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Vender sin internet de punta a punta (spec 003).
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

  Future<void> show(WidgetTester tester, Staff staff) async {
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
        ],
        child: MaterialApp(
          home: HomeScreen(staff: staff, info: info),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await settle(tester);
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('ask-text')), text);
    await tap(tester, const Key('ask-ok'));
  }

  void expectTotal(WidgetTester tester, String total) => expect(
    find.descendant(
      of: find.byKey(const Key('order-total')),
      matching: find.text(total),
    ),
    findsOneWidget,
  );

  testWidgets('mesa: agrega, envia, anula un item, cobra y anula el cobro', (
    tester,
  ) async {
    await show(tester, owner);
    await tester.enterText(find.byKey(const Key('opening-cash')), '50000');
    await tap(tester, const Key('open-shift'));

    await tap(tester, const Key('new-order'));
    await tester.tap(find.text('Mesa'));
    await settle(tester);
    await tap(tester, const Key('order-create'));
    expect(find.byKey(const Key('order-error')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('table-label')), '4');
    await tap(tester, const Key('order-create'));
    expect(find.text('Mesa 4 · C1-0001'), findsOneWidget);

    // Empanada con adicionales: dialogo con cantidad, salsa y nota.
    await tap(tester, empanada);
    await tap(tester, const Key('qty-plus'));
    await tap(tester, const Key('qty-plus'));
    await tap(tester, const Key('qty-minus'));
    await tap(tester, const Key('option-01JF0000000000000000000014'));
    await tester.enterText(find.byKey(const Key('item-note')), 'Doradas');
    await tap(tester, const Key('item-add'));
    final lines = find.byKey(const Key('order-lines'));
    for (final text in ['Sin enviar', 'Empanada', '2']) {
      expect(
        find.descendant(of: lines, matching: find.text(text)),
        findsOneWidget,
      );
    }
    expect(find.text('Enviar 2 a cocina'), findsOneWidget);
    expect(find.text('Aji · Doradas'), findsOneWidget);
    expectTotal(tester, r'$ 5.000');

    await tap(tester, const Key('order-send'));
    expect(find.text('Enviado a cocina'), findsOneWidget);

    await tap(tester, empanada);
    await tap(tester, const Key('item-add'));
    expectTotal(tester, r'$ 7.500');

    // Quitar lo que no ha salido no pide motivo; anular lo enviado si.
    final removes = find.byIcon(Icons.close);
    await tester.ensureVisible(removes.first);
    await tester.pumpAndSettle();
    await tester.tap(removes.first);
    await settle(tester);
    expectTotal(tester, r'$ 5.000');
    await tester.ensureVisible(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).first);
    await settle(tester);
    await answer(tester, 'Se quemaron');
    expectTotal(tester, r'$ 0');

    await tap(tester, empanada);
    await tap(tester, const Key('item-add'));

    // Descuento del dueno.
    await tap(tester, const Key('order-discount'));
    await answer(tester, '20');
    await answer(tester, 'Cliente frecuente');
    expectTotal(tester, r'$ 2.000');

    await tap(tester, const Key('order-pay'));
    await tester.enterText(find.byKey(const Key('pay-cash')), '1000');
    await settle(tester);
    expect(find.text('Falta efectivo para cubrir el total.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('pay-cash')), '10000');
    await settle(tester);
    expect(find.text(r'Efectivo de la venta $ 2.000'), findsOneWidget);
    expect(
      tester.widget<MoneyText>(find.byKey(const Key('pay-change'))).amount,
      8000,
    );
    await tap(tester, const Key('pay-confirm'));
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);

    await tap(tester, const Key('nav-shift'));
    expect(find.byKey(const Key('paid-C1-0001')), findsOneWidget);
    await tap(tester, const Key('void-C1-0001'));
    await answer(tester, 'Cliente se fue');
    expect(find.text('Aún no hay pedidos cobrados.'), findsOneWidget);

    final types = await tester.runAsync(
      () async => [for (final e in await db.select(db.outbox).get()) e.type],
    );
    expect(
      types,
      containsAllInOrder([
        'shift.opened',
        'order.created',
        'order.item_added',
        'order.sent',
        'order.item_removed',
        'order.discount_applied',
        'order.paid',
        'order.voided',
      ]),
    );
  });

  testWidgets('domicilio y mesa abierta al cerrar el turno', (tester) async {
    const cashier = Staff(id: 'S1', name: 'Ana', role: 'cashier', pinHash: '');
    await show(tester, cashier);
    await tester.enterText(find.byKey(const Key('opening-cash')), '0');
    await tap(tester, const Key('open-shift'));

    await tap(tester, const Key('new-order'));
    await tester.tap(find.text('Domicilio'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('customer-name')), 'Luz');
    await tester.enterText(
      find.byKey(const Key('customer-phone')),
      '3001112233',
    );
    await tester.enterText(find.byKey(const Key('customer-address')), 'Cra 1');
    await tester.enterText(find.byKey(const Key('delivery-fee')), '3.000');
    await tap(tester, const Key('order-create'));
    expect(find.text('Domicilio Luz · C1-0001'), findsOneWidget);
    expect(find.byKey(const Key('order-discount')), findsNothing);
    await tap(tester, empanada);
    await tap(tester, const Key('item-add'));
    expect(find.text(r'Domicilio: $ 3.000'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    final open = find.byKey(const Key('open-order-C1-0001'));
    for (final text in ['Domicilio Luz', r'$ 5.500']) {
      expect(
        find.descendant(of: open, matching: find.text(text)),
        findsOneWidget,
      );
    }

    await tap(tester, const Key('nav-shift'));
    await tap(tester, const Key('close-shift'));
    // Se avisa desde el principio y no deja cerrar (RF-018-11, CA-018-05).
    expect(find.text(r'Queda 1 pedido abierto por $ 5.500'), findsOneWidget);
    VoidCallback? confirm() => tester
        .widget<FilledButton>(find.byKey(const Key('close-confirm')))
        .onPressed;
    expect(confirm(), isNull);
    await tester.enterText(find.byKey(const Key('counted-cash')), '0');
    await tap(tester, const Key('carry-over'));
    expect(find.byKey(const Key('close-open-orders')), findsNothing);
    expect(confirm(), isNotNull);
    await tap(tester, const Key('close-confirm'));
    expect(find.text('Turno cerrado'), findsOneWidget);
  });
}
