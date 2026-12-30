import 'package:cartica_pos/src/data/api/floor_models.dart';
import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/ui/floor_plan.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Plano del restaurante en la caja (spec 017).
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

  Future<void> load({bool withFloor = true}) async {
    db = memoryDatabase();
    await LocalStore(db).saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
    final json = contractExample('menu');
    if (!withFloor) {
      json.remove('floor');
    }
    await MenuRepository(db, EventRecorder(db)).apply(MenuDto.fromJson(json));
  }

  tearDown(() => db.close());

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(1366, 768),
  }) async {
    tester.view.physicalSize = size;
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
        child: const MaterialApp(
          home: HomeScreen(staff: owner, info: info),
        ),
      ),
    );
    await settle(tester);
    await tester.enterText(find.byKey(const Key('opening-cash')), '0');
    await tester.tap(find.byKey(const Key('open-shift')));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await settle(tester);
  }

  testWidgets('abre la mesa 4 tocandola y luego sigue su pedido (CA-017-02)', (
    tester,
  ) async {
    await load();
    await show(tester);

    // Con turno abierto la caja ya esta en Mesas (RF-018-03).
    expect(find.byKey(const Key('floor-canvas')), findsOneWidget);
    expect(find.text('Barra'), findsOneWidget);
    await tap(tester, const Key('floor-table-4'));
    expect(find.text('Mesa 4 · C1-0001'), findsOneWidget);

    await tester.pageBack();
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp(r'Mesa 4, ocupada')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('floor-canvas')),
        matching: find.text('0 min'),
      ),
      findsOneWidget,
    );
    await tap(tester, const Key('floor-table-4'));
    expect(find.text('Mesa 4 · C1-0001'), findsOneWidget);

    final orders = await OrderRepository(
      db,
      EventRecorder(db),
      LocalStore(db),
    ).openOrders();
    expect(orders, hasLength(1));
  });

  testWidgets(
    'la caja pide la cuenta y cambia de mesa (RF-012-05, RF-012-07)',
    (tester) async {
      await load();
      await show(tester);
      await tap(tester, const Key('floor-table-4'));
      await tap(tester, const Key('add-01JF0000000000000000000012'));
      await tap(tester, const Key('item-add'));
      await tap(tester, const Key('order-bill'));
      expect(find.textContaining('Cuenta pedida'), findsWidgets);
      expect(find.text('Tomó: Ana · Cuenta pedida'), findsOneWidget);

      await tap(tester, const Key('order-move'));
      await tester.enterText(find.byKey(const Key('ask-text')), '7');
      await tap(tester, const Key('ask-ok'));
      expect(find.text('Mesa 7 · C1-0001'), findsOneWidget);
      final events = await db.select(db.outbox).get();
      expect(
        events.map((e) => e.type),
        containsAll(['order.bill_requested', 'order.table_changed']),
      );
    },
  );

  testWidgets('sin plano se escribe la mesa como antes (RF-017-06)', (
    tester,
  ) async {
    await load(withFloor: false);
    await show(tester);

    expect(find.byKey(const Key('floor-canvas')), findsNothing);
    await tap(tester, const Key('new-order'));
    await tester.tap(find.text('Mesa'));
    await settle(tester);
    expect(find.byKey(const Key('floor-canvas')), findsNothing);
    expect(find.byKey(const Key('table-label')), findsOneWidget);
  });

  group('escala sin perder proporcion (RNF-017-01)', () {
    const areas = [
      FloorArea(
        id: 'a',
        name: 'Salon',
        width: 20,
        height: 10,
        tables: [
          FloorTable(
            id: 't',
            name: '1',
            seats: 2,
            shape: 'square',
            x: 18,
            y: 8,
            width: 2,
            height: 2,
          ),
        ],
        elements: [
          FloorElement(id: 'w', kind: 'wall', x: 0, y: 0, width: 20, height: 1),
        ],
      ),
      FloorArea(id: 'b', name: 'Terraza', width: 8, height: 8),
    ];

    for (final width in [360.0, 1920.0]) {
      testWidgets('a $width px', (tester) async {
        tester.view.physicalSize = Size(width, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        FloorTable? tapped;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: FloorPlanView(
                  areas: areas,
                  orders: [
                    OrderView(
                      id: 'o',
                      number: 'C1-0001',
                      kind: OrderKind.table,
                      status: OrderStatus.open,
                      lines: const [],
                      discount: 0,
                      deliveryFee: 0,
                      createdAt: DateTime.utc(2026, 1, 1, 12),
                      tableLabel: '1',
                    ),
                  ],
                  now: DateTime.utc(2026, 1, 1, 12, 25),
                  onTable: (table, _) => tapped = table,
                ),
              ),
            ),
          ),
        );
        final canvas = tester.getSize(find.byKey(const Key('floor-canvas')));
        expect(canvas.width, lessThanOrEqualTo(width));
        expect(canvas.width / canvas.height, closeTo(2, 0.01));

        // La mesa de la esquina queda adentro y se puede tocar.
        final table = tester.getRect(find.byKey(const Key('floor-table-1')));
        expect(table.right, lessThanOrEqualTo(width));
        expect(find.text('25 min'), findsOneWidget);
        await tester.tap(find.byKey(const Key('floor-table-1')));
        expect(tapped?.name, '1');
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('floor-area-1')));
        await tester.pumpAndSettle();
        final terrace = tester.getSize(find.byKey(const Key('floor-canvas')));
        expect(terrace.width, closeTo(terrace.height, 0.01));
      });
    }
  });
}
