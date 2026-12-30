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
import 'package:cartica_pos/src/features/shift/shift_repository.dart';
import 'package:cartica_pos/src/features/sync/sync_service.dart';
import 'package:cartica_pos/src/features/sync/sync_status.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:cartica_pos/src/ui/theme/cartica_theme.dart';
import 'package:cartica_pos/src/ui/widgets/order_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Navegacion, Mesas y conexion del rediseno (spec 018).
void main() {
  late AppDatabase db;
  late EventRecorder events;
  late OrderRepository orders;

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

  setUp(() async {
    db = memoryDatabase();
    events = EventRecorder(db);
    final store = LocalStore(db);
    await store.saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
    final menu = MenuRepository(db, events);
    await menu.apply(MenuDto.fromJson(contractExample('menu')));
    await ShiftRepository(db, events).open(staff: owner, openingCash: 0);
    orders = OrderRepository(db, events, store);
  });
  tearDown(() => db.close());

  Future<OrderView> order(String table) =>
      orders.create(staff: owner, kind: OrderKind.table, tableLabel: table);

  Future<OrderView> withFood(OrderView view) async {
    final menu = await MenuRepository(db, events).load();
    await orders.addItem(
      staff: owner,
      orderId: view.id,
      product: menu.first.products.first,
    );
    return view;
  }

  Future<void> show(
    WidgetTester tester, {
    Staff staff = owner,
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
        child: MaterialApp(
          theme: carticaTheme(),
          home: HomeScreen(staff: staff, info: info),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('entra en Mesas y la cuenta pedida va primero (CA-018-01)', (
    tester,
  ) async {
    await withFood(await order('4'));
    final billed = await withFood(await order('7'));
    await orders.requestBill(staff: owner, orderId: billed.id);
    await show(tester);

    expect(find.byKey(const Key('floor-canvas')), findsOneWidget);
    expect(find.text('2 pedidos abiertos'), findsOneWidget);
    final tiles = tester.widgetList<OrderTile>(find.byType(OrderTile)).toList();
    expect(tiles.map((t) => t.order.tableLabel), ['7', '4']);
    expect(find.textContaining('Pidió la cuenta,'), findsOneWidget);

    // Seguir una mesa toma un solo toque.
    await tester.tap(find.byType(OrderTile).first);
    await settle(tester);
    expect(find.textContaining('Mesa 7'), findsWidgets);
    // La navegacion sigue ahi y devuelve a la seccion.
    await tester.tap(find.byKey(const Key('nav-orders')));
    await settle(tester);
    expect(find.byType(OrderTile), findsNWidgets(2));
  });

  testWidgets('lo que abre un mesero aparece solo en Mesas', (tester) async {
    await show(tester);
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);
    await tester.runAsync(() => order('4'));
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(find.text('1 pedido abierto'), findsOneWidget);
  });

  testWidgets('en el celular las mesas son botones (RF-018-04)', (
    tester,
  ) async {
    await order('4');
    await order('Patio');
    await show(tester, size: const Size(360, 640));

    expect(find.byKey(const Key('floor-grid')), findsOneWidget);
    expect(find.byKey(const Key('floor-canvas')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Mesa 4, ocupada')), findsOneWidget);
    // La mesa que no esta dibujada no se pierde.
    await tester.scrollUntilVisible(
      find.byType(OrderTile),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Mesa Patio'), findsOneWidget);

    // Adentro de un pedido la barra se esconde y el boton de atras del
    // sistema vuelve a Mesas.
    expect(find.byKey(const Key('nav-tables')), findsOneWidget);
    await tester.tap(find.byType(OrderTile));
    await settle(tester);
    expect(find.byKey(const Key('nav-tables')), findsNothing);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byKey(const Key('nav-tables')), findsOneWidget);
  });

  testWidgets('sin internet avisa las ventas y deja vender (CA-018-04)', (
    tester,
  ) async {
    for (var i = 0; i < 12; i++) {
      await events.record(type: 'order.paid', payload: const {});
    }
    await show(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    await tester.runAsync(
      () => container
          .read(syncStatusProvider.notifier)
          .reload(SyncOutcome.offline),
    );
    await settle(tester);

    expect(find.text('Sin internet. Sigue vendiendo normal.'), findsOneWidget);
    expect(find.textContaining('12 ventas guardadas'), findsOneWidget);
    await tester.tap(find.byKey(const Key('floor-table-4')));
    await settle(tester);
    expect(find.textContaining('Mesa 4'), findsWidgets);
  });

  group('cada rol ve lo suyo (CA-018-06)', () {
    const cash = ['nav-tables', 'nav-orders', 'open-menu', 'nav-shift'];
    const seen = {
      'owner': cash,
      'cashier': cash,
      'kitchen': ['open-menu'],
      'waiter': ['open-menu'],
    };
    for (final MapEntry(key: role, value: keys) in seen.entries) {
      testWidgets(role, (tester) async {
        await show(
          tester,
          staff: Staff(id: 'S9', name: 'Luz', role: role, pinHash: ''),
        );
        for (final key in cash) {
          expect(
            find.byKey(Key(key)),
            keys.contains(key) ? findsOneWidget : findsNothing,
            reason: '$role $key',
          );
        }
        expect(
          find.byKey(const Key('new-order')),
          keys == cash ? findsOneWidget : findsNothing,
        );
        if (keys != cash) {
          expect(find.text('Tu rol no abre ni cierra turnos.'), findsOneWidget);
          return;
        }
        await tester.tap(find.byKey(const Key('nav-shift')));
        await settle(tester);
        for (final key in ['open-printers', 'open-principal']) {
          expect(
            find.byKey(Key(key)),
            role == 'owner' ? findsOneWidget : findsNothing,
          );
        }
      });
    }
  });

  group('no se desborda (RNF-018-03)', () {
    for (final size in const [
      Size(360, 640),
      Size(1024, 600),
      Size(1366, 768),
      Size(1920, 1080),
    ]) {
      testWidgets('${size.width.toInt()} x ${size.height.toInt()}', (
        tester,
      ) async {
        await withFood(await order('4'));
        await show(tester, size: size);
        expect(tester.takeException(), isNull);
        for (final key in ['nav-orders', 'open-menu', 'nav-shift']) {
          await tester.tap(find.byKey(Key(key)));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: key);
        }
      });
    }
  });

  group('reglas de pantalla', () {
    test('el tiempo abierto es corto', () {
      final from = DateTime.utc(2026, 1, 1, 12);
      String at(int minutes) =>
          elapsedLabel(from, from.add(Duration(minutes: minutes)));
      expect(at(-1), '0 min');
      expect(at(52), '52 min');
      expect(at(60), '1 h 00');
      expect(at(70), '1 h 10');
    });

    test('el texto cumple 4,5:1 (RNF-018-02)', () {
      const c = CarticaColors();
      final pairs = {
        'texto': (c.ink, c.sunken),
        'texto suave': (c.muted, c.sunken),
        'texto suave sobre plano': (c.muted, c.planElement),
        'boton': (c.surface, c.brand),
        'boton apagado': (c.muted, c.disabled),
        'tinte rojo': (c.brandText, c.brandTint),
        'aviso': (c.warnInk, c.warnTint),
        'cuenta': (c.billInk, c.bill),
        'verde': (c.ok, c.surface),
        'verde sobre fondo': (c.ok, c.sunken),
        'verde sobre tinte': (c.ok, c.okTint),
      };
      for (final MapEntry(key: name, value: (text, back)) in pairs.entries) {
        final a = text.computeLuminance();
        final b = back.computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: name);
      }
    });
  });
}
