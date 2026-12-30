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
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:cartica_pos/src/ui/pay_screen.dart';
import 'package:cartica_pos/src/ui/theme/cartica_theme.dart';
import 'package:cartica_pos/src/ui/widgets/keypad.dart';
import 'package:cartica_pos/src/ui/widgets/order_tile.dart';
import 'package:cartica_pos/src/ui/widgets/product_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Tomar el pedido y cobrar con el rediseno (spec 018).
void main() {
  // Un aviso encima de un boton es un fallo, no una advertencia.
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);
  late AppDatabase db;
  late OrderRepository orders;

  const owner = Staff(
    id: '01JF0000000000000000000002',
    name: 'Ana',
    role: 'owner',
    pinHash: '',
  );

  String id(int n) => '01JF00000000000000000001${n.toString().padLeft(2, '0')}';

  Map<String, Object?> menuJson() => contractExample('menu')
    ..['categories'] = [
      {'id': id(1), 'name': 'Fritos', 'position': 0},
      {'id': id(2), 'name': 'Bebidas', 'position': 1},
    ]
    ..['products'] = [
      for (final (n, category, name, price) in [
        (11, 1, 'Patacón', 65000),
        (12, 1, 'Yuca frita', 6000),
        (13, 2, 'Limonada natural', 5000),
      ])
        {
          'id': id(n),
          'category_id': id(category),
          'station_id': '01JF0000000000000000000010',
          'name': name,
          'description': null,
          'price': price,
          'position': n,
          'is_sold_out': false,
          'sold_out_changed_at': null,
          'modifier_group_ids': <String>[],
        },
    ];

  setUp(() async {
    db = memoryDatabase();
    final events = EventRecorder(db);
    final store = LocalStore(db);
    await store.saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
    await MenuRepository(db, events).apply(MenuDto.fromJson(menuJson()));
    await ShiftRepository(db, events).open(staff: owner, openingCash: 0);
    orders = OrderRepository(db, events, store);
    await orders.create(staff: owner, kind: OrderKind.table, tableLabel: '4');
  });
  tearDown(() => db.close());

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
  }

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
        child: MaterialApp(
          theme: carticaTheme(),
          home: const HomeScreen(
            staff: owner,
            info: RegisterInfo(
              merchantName: 'Fritos',
              registerName: 'Caja 1',
              prefix: 'C1',
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tap(tester, 'floor-table-4');
  }

  int money(WidgetTester tester, String key) =>
      tester.widget<MoneyText>(find.byKey(Key(key))).amount;

  String field(WidgetTester tester, String key) =>
      tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

  testWidgets('busca sin tildes, agrega y cuenta (CA-018-02)', (tester) async {
    await show(tester);
    expect(find.byType(ProductTile), findsNWidgets(3));
    await tap(tester, 'category-${id(2)}');
    expect(find.byType(ProductTile), findsOneWidget);

    // Buscar mira toda la carta, no solo la categoria abierta.
    await tester.enterText(find.byKey(const Key('product-search')), 'PATACON');
    await settle(tester);
    expect(find.byType(ProductTile), findsOneWidget);
    await tap(tester, 'add-${id(11)}');
    await tap(tester, 'add-${id(11)}');
    expect(tester.widget<ProductTile>(find.byType(ProductTile)).units, 2);
    expect(find.text('Enviar 2 a cocina'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('product-search')), 'sushi');
    await settle(tester);
    expect(find.byKey(const Key('products-empty')), findsOneWidget);
    await tap(tester, 'product-search-clear');
    await tap(tester, 'category-all');
    expect(find.byType(ProductTile), findsNWidgets(3));

    // Lo enviado queda aparte de lo nuevo (RF-018-06).
    await tap(tester, 'order-send');
    expect(find.text('Todo enviado'), findsOneWidget);
    await tap(tester, 'add-${id(13)}');
    expect(find.text('Sin enviar'), findsOneWidget);
    expect(find.text('En cocina'), findsOneWidget);
    expect(find.text('Enviar 1 a cocina'), findsOneWidget);
  });

  testWidgets('cobra con un billete en tres toques (CA-018-03)', (
    tester,
  ) async {
    await show(tester);
    await tap(tester, 'add-${id(11)}');
    await tap(tester, 'order-pay');
    await tap(tester, 'pay-bill-100000');
    expect(money(tester, 'pay-change'), 35000);
    await tap(tester, 'pay-confirm');
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);
    final paid = await tester.runAsync(
      () async => (await db.select(db.orders).get()).single.status,
    );
    expect(paid, 'paid');
  });

  testWidgets('teclado, exacto y pago dividido (RF-018-07)', (tester) async {
    await show(tester);
    await tap(tester, 'add-${id(11)}');
    await tap(tester, 'order-pay');

    // La primera tecla reemplaza lo propuesto.
    for (final key in ['pad-7', 'pad-0', 'pad-00', 'pad-0', 'pad-back']) {
      await tap(tester, key);
    }
    expect(field(tester, 'pay-cash'), '7.000');
    expect(find.byKey(const Key('pay-error')), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pay-confirm')))
          .onPressed,
      isNull,
    );
    // Con efectivo parcial, el otro medio toma lo que falta.
    await tap(tester, 'method-transfer');
    expect(field(tester, 'pay-transfer'), '58.000');
    expect(money(tester, 'pay-change'), 0);

    // Exacto en transferencia no toca el efectivo escrito.
    await tap(tester, 'pay-exact');
    expect(field(tester, 'pay-transfer'), '58.000');

    // Sin nada escrito, tocar otro medio pasa todo para alla.
    await tester.pageBack();
    await settle(tester);
    await tap(tester, 'order-pay');
    await tap(tester, 'method-transfer');
    expect(field(tester, 'pay-transfer'), '65.000');
    expect(field(tester, 'pay-cash'), '0');
    await tap(tester, 'method-card');
    expect(field(tester, 'pay-transfer'), '0');
    expect(field(tester, 'pay-card'), '65.000');
    // Escribir menos deja el resto en efectivo.
    await tester.enterText(find.byKey(const Key('pay-card')), '40000');
    await settle(tester);
    expect(field(tester, 'pay-cash'), '25.000');
    await tap(tester, 'method-cash');
    expect(field(tester, 'pay-card'), '40.000');
    await tap(tester, 'pay-bill-30000');
    expect(money(tester, 'pay-change'), 5000);
    await tap(tester, 'pay-exact');
    expect(money(tester, 'pay-change'), 0);
    await tap(tester, 'pay-confirm');
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);
  });

  testWidgets('en el celular la lista se abre desde abajo', (tester) async {
    await show(tester, size: const Size(360, 640));
    await tap(tester, 'add-${id(11)}');
    expect(find.text('Ver pedido (1)'), findsOneWidget);
    expect(money(tester, 'order-total'), 65000);
    await tap(tester, 'order-open-cart');
    expect(find.byKey(const Key('order-lines')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tap(tester, 'order-pay');
    expect(tester.takeException(), isNull);
    await tap(tester, 'pay-bill-100000');
    expect(money(tester, 'pay-change'), 35000);
    await tap(tester, 'pay-confirm');
    // Vuelve a Mesas, no a la lista del pedido cobrado.
    expect(find.byKey(const Key('floor-grid')), findsOneWidget);
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);
  });

  for (final size in const [
    Size(360, 640),
    Size(1024, 600),
    Size(1920, 1080),
  ]) {
    testWidgets('pedido y cobro sin desbordes, botones de 48 dp: $size', (
      tester,
    ) async {
      await show(tester, size: size);
      await tap(tester, 'add-${id(11)}');
      await tap(tester, 'order-send');
      void check(String where) {
        expect(tester.takeException(), isNull, reason: where);
        for (final type in [FilledButton, OutlinedButton, TextButton]) {
          for (final e in find.bySubtype<ButtonStyleButton>().evaluate()) {
            if (e.widget.runtimeType == type) {
              final s = e.size!;
              expect(
                s.height >= 48 && s.width >= 48,
                isTrue,
                reason: '$where: ${e.widget.key} $s',
              );
            }
          }
        }
      }

      check('pedido');
      await tap(tester, 'order-pay');
      check('cobro');
    });
  }

  test('atajos de efectivo (plan 018)', () {
    expect(cashShortcuts(65000), [70000, 80000, 100000]);
    expect(cashShortcuts(2000), [5000, 10000, 100000]);
    expect(cashShortcuts(100000), isEmpty);
    expect(cashShortcuts(98000), [100000]);
    expect(cashShortcuts(0), isEmpty);
  });

  test('comparar sin tildes ni mayusculas', () {
    expect(foldText('Limón ÑAME'), 'limon name');
  });

  test('puntos de miles al escribir', () {
    TextEditingValue type(String text) => CopInputFormatter().formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: text),
    );
    expect(type('12500').text, '12.500');
    expect(type('12.5000').text, '125.000');
    expect(type('abc').text, 'abc');
    expect(type('10,5').text, '10,5');
  });
}
