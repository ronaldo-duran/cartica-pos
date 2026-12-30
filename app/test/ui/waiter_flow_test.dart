import 'dart:convert';

import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/lan/device_registry.dart';
import 'package:cartica_pos/src/features/lan/lan_api.dart';
import 'package:cartica_pos/src/features/lan/principal_controller.dart';
import 'package:cartica_pos/src/features/lan/waiter_link_store.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/features/shift/shift_repository.dart';
import 'package:cartica_pos/src/ui/app.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// El celular del mesero contra la caja principal (specs 011 y 012). La red
/// se simula llamando directo a la caja principal.
void main() {
  late AppDatabase principal;
  late AppDatabase phone;
  late DeviceRegistry registry;
  late LanApi api;
  late OrderRepository orders;
  var offline = false;
  final sent = <int>[];
  final bills = <String>[];

  const owner = Staff(
    id: '01JF0000000000000000000002',
    name: 'Ana',
    role: 'owner',
    pinHash: '',
  );
  const empanada = '01JF0000000000000000000012';

  setUp(() async {
    offline = false;
    sent.clear();
    bills.clear();
    principal = memoryDatabase();
    phone = memoryDatabase();
    final store = LocalStore(principal);
    await store.saveBootstrap(
      BootstrapDto.fromJson(
        bootstrapJson(
          staff: [
            {
              'id': owner.id,
              'name': 'Ana',
              'role': 'owner',
              'pin_hash': pinHash('1111'),
              'is_active': true,
            },
            {
              'id': '01JF0000000000000000000003',
              'name': 'Luis',
              'role': 'waiter',
              'pin_hash': pinHash('4444'),
              'is_active': true,
            },
          ],
        ),
      ),
      now: DateTime.utc(2026),
    );
    final events = EventRecorder(principal);
    final menu = MenuRepository(principal, events);
    await menu.apply(MenuDto.fromJson(contractExample('menu')));
    orders = OrderRepository(principal, events, store);
    await ShiftRepository(principal, events).open(staff: owner, openingCash: 0);
    registry = DeviceRegistry(principal);
    api = LanApi(
      registry: registry,
      orders: orders,
      menu: menu,
      store: store,
      onSent: (_, batch) => sent.add(batch),
      onBillRequested: (order) => bills.add(order.number),
    );
  });

  tearDown(() async {
    await principal.close();
    await phone.close();
  });

  http.Client network() => MockClient((request) async {
    if (offline) {
      throw http.ClientException('sin red');
    }
    final result = await api.handle(
      request.method,
      request.url.path,
      request.headers,
      request.body.isEmpty ? null : jsonDecode(request.body),
    );
    return http.Response(
      jsonEncode(result.body),
      result.status,
      headers: {'content-type': 'application/json'},
    );
  });

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await settle(tester);
  }

  Future<void> pin(WidgetTester tester, String digits) async {
    for (final d in digits.split('')) {
      await tap(tester, Key('pin-$d'));
    }
    await tap(tester, const Key('pin-ok'));
  }

  Future<void> poll(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
  }

  testWidgets(
    'empareja, toma la mesa 4, envia y pide la cuenta en 360 px (CA-012-02)',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(phone),
            tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
            waiterLinkStoreProvider.overrideWithValue(MemoryWaiterLinkStore()),
            httpClientProvider.overrideWithValue(network()),
          ],
          child: const CarticaPosApp(),
        ),
      );
      await settle(tester);

      await tap(tester, const Key('waiter-mode'));
      final code = registry.startPairing(staffId: owner.id).code;
      await tester.enterText(find.byKey(const Key('waiter-host')), '10.0.0.2');
      await tester.enterText(find.byKey(const Key('waiter-code')), code);
      await tester.enterText(find.byKey(const Key('waiter-name')), 'Luis');
      await tap(tester, const Key('waiter-pair'));

      await pin(tester, '9999');
      expect(find.textContaining('PIN incorrecto'), findsOneWidget);
      await pin(tester, '4444');
      expect(find.text('Mesas · Luis'), findsOneWidget);

      // El plano llego de la caja principal.
      await tap(tester, const Key('floor-table-4'));
      expect(find.text('Mesa 4 · C1-0001'), findsOneWidget);

      await tap(tester, const Key('waiter-add-$empanada'));
      await tap(tester, const Key('item-add'));
      expect(find.text('Lleva 1 producto'), findsOneWidget);
      expect(find.text('Enviar 1 a cocina'), findsOneWidget);

      // La lista se abre ahi mismo y "volver" regresa a la carta.
      await tap(tester, const Key('waiter-toggle-lines'));
      final lines = find.byKey(const Key('waiter-order-lines'));
      Finder inLines(String text) =>
          find.descendant(of: lines, matching: find.text(text));
      expect(inLines('Empanada'), findsOneWidget);
      expect(inLines('Sin enviar'), findsOneWidget);

      await tap(tester, const Key('waiter-send'));
      expect(sent, [1]);
      expect(inLines('En cocina'), findsOneWidget);
      expect(find.byTooltip('Anular'), findsNothing);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(lines, findsNothing);
      expect(find.byKey(const Key('waiter-add-$empanada')), findsOneWidget);

      await tap(tester, const Key('waiter-bill'));
      expect(bills, ['C1-0001']);
      expect(find.textContaining('Cuenta pedida'), findsWidgets);
      expect(tester.takeException(), isNull);

      // La caja principal ve el pedido con la cuenta pedida y quien lo tomo.
      final open = (await orders.openOrders()).single;
      expect(open.billRequested, isTrue);
      expect(open.createdByName, 'Luis');

      await tester.pageBack();
      await settle(tester);
      expect(
        find.bySemanticsLabel(RegExp('Mesa 4, cuenta pedida')),
        findsOneWidget,
      );

      // Sin la caja: lo dice y no da nada por hecho (CA-012-03).
      offline = true;
      await poll(tester);
      expect(find.byKey(const Key('waiter-offline')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('waiter-table')));
      await tester.enterText(find.byKey(const Key('waiter-table')), '9');
      await tap(tester, const Key('waiter-open'));
      expect(find.textContaining('Sin conexión con la caja'), findsWidgets);
      expect((await orders.openOrders()).length, 1);

      // Vuelve la red; el dueno quita el celular y vuelve a emparejar
      // (CA-011-02).
      offline = false;
      await poll(tester);
      expect(find.byKey(const Key('waiter-offline')), findsNothing);
      await registry.remove((await registry.list()).single.id);
      await poll(tester);
      expect(find.byKey(const Key('link-code')), findsOneWidget);
    },
  );

  testWidgets('el dueno enciende la caja principal y empareja (RF-011-01)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(principal),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          httpClientProvider.overrideWithValue(
            (FakeCloud()..offline = true).client,
          ),
          lanPortProvider.overrideWithValue(0),
          localAddressesProvider.overrideWithValue(
            () async => ['192.168.1.20'],
          ),
        ],
        child: const MaterialApp(
          home: HomeScreen(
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
    await tap(tester, const Key('nav-shift'));
    await tap(tester, const Key('open-principal'));
    await tester.tap(find.byKey(const Key('principal-switch')));
    for (var i = 0; i < 5; i++) {
      await settle(tester);
    }
    expect(find.textContaining('192.168.1.20'), findsOneWidget);
    expect(
      await LocalStore(principal).readSetting(PrincipalController.settingKey),
      '1',
    );

    await tap(tester, const Key('principal-pair'));
    final code = tester.widget<Text>(find.byKey(const Key('principal-code')));
    expect(code.data, hasLength(6));

    // Un celular emparejado aparece y se puede quitar.
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('principal-code'))),
    );
    final device = await container
        .read(deviceRegistryProvider)
        .pair(code: code.data!, name: 'Celular de Luis');
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(find.text('Celular de Luis'), findsOneWidget);
    expect(find.byKey(const Key('principal-code')), findsNothing);
    await tap(tester, Key('device-remove-${device.deviceId}'));
    expect(find.text('Celular de Luis'), findsNothing);

    await tester.tap(find.byKey(const Key('principal-switch')));
    for (var i = 0; i < 5; i++) {
      await settle(tester);
    }
    expect(
      await LocalStore(principal).readSetting(PrincipalController.settingKey),
      '0',
    );
  });
}
