import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/breb/sms_parser.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/lan/device_registry.dart';
import 'package:cartica_pos/src/features/lan/lan_api.dart';
import 'package:cartica_pos/src/features/lan/lan_client.dart';
import 'package:cartica_pos/src/features/lan/lan_protocol.dart';
import 'package:cartica_pos/src/features/lan/lan_server.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/shift/shift_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers.dart';

/// Caja principal y celular del mesero por la red del local, de verdad
/// sobre un puerto local (specs 011 y 012).
void main() {
  late AppDatabase db;
  late DeviceRegistry registry;
  late LanApi api;
  late LanServer server;
  late LanClient client;
  late http.Client httpClient;
  late String host;
  var now = DateTime.utc(2026, 12, 11, 18);
  final sent = <(String, int)>[];
  final bills = <String>[];
  final smsIn = <BrebSms>[];

  const owner = Staff(
    id: '01JF0000000000000000000002',
    name: 'Ana',
    role: 'owner',
    pinHash: '',
  );

  setUp(() async {
    now = DateTime.utc(2026, 12, 11, 18);
    sent.clear();
    bills.clear();
    smsIn.clear();
    db = memoryDatabase();
    final store = LocalStore(db);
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
            {
              'id': '01JF0000000000000000000004',
              'name': 'Cocina',
              'role': 'kitchen',
              'pin_hash': pinHash('3333'),
              'is_active': true,
            },
          ],
        ),
      ),
      now: now,
    );
    final events = EventRecorder(db, clock: () => now);
    final menu = MenuRepository(db, events);
    await menu.apply(MenuDto.fromJson(contractExample('menu')));
    final orders = OrderRepository(db, events, store);
    await ShiftRepository(db, events).open(staff: owner, openingCash: 0);
    registry = DeviceRegistry(db, clock: () => now);
    api = LanApi(
      registry: registry,
      orders: orders,
      menu: menu,
      store: store,
      clock: () => now,
      onSent: (order, batch) => sent.add((order.number, batch)),
      onBillRequested: (order) => bills.add(order.number),
      onSms: (sms) async {
        smsIn.add(sms);
        return sms.amount == 58000;
      },
    );
    server = LanServer(api);
    await server.start(port: 0);
    host = '127.0.0.1:${server.port}';
    httpClient = http.Client();
    client = LanClient(httpClient);
  });

  tearDown(() async {
    httpClient.close();
    await server.stop();
    await db.close();
  });

  Future<WaiterLink> pair() async {
    final code = registry.startPairing(staffId: owner.id).code;
    return client.pair(host: host, code: code, name: 'Celular de Luis');
  }

  test('empareja, entra con PIN, toma el pedido y pide la cuenta (CA-011-01, CA-012-02)', () async {
    final link = await pair();
    expect(link.merchantName, isNotEmpty);
    expect((await registry.list()).single.name, 'Celular de Luis');
    // El codigo sirve una sola vez.
    expect(registry.currentCode, isNull);

    final luis = await client.signIn(link, '4444');
    expect(luis.name, 'Luis');

    final menu = MenuDto.fromJson(await client.menu(link, luis));
    expect(menu.floor.single.tables.single.name, '4');

    var order = await client.openTable(link, luis, '4');
    expect(order.tableLabel, '4');
    order = await client.addItem(
      link,
      luis,
      orderId: order.id,
      productId: '01JF0000000000000000000012',
      quantity: 2,
      optionIds: ['01JF0000000000000000000014'],
      note: 'Doradas',
    );
    expect(order.lines.single.quantity, 2);
    expect(order.lines.single.sent, isFalse);

    order = await client.send(link, luis, order.id);
    expect(order.lines.single.sent, isTrue);
    expect(sent, [('C1-0001', 1)]);

    order = await client.requestBill(link, luis, order.id);
    expect(order.billRequested, isTrue);
    expect(bills, ['C1-0001']);
    expect(order.createdByName, 'Luis');

    final state = await client.state(link, luis);
    expect(state.orders.single.billRequested, isTrue);

    // La caja principal ve el pedido con los eventos a nombre de Luis.
    final outbox = await db.select(db.outbox).get();
    expect(
      outbox.where((e) => e.type == 'order.bill_requested').single.staffId,
      '01JF0000000000000000000003',
    );
  });

  test(
    'dos meseros sobre la misma mesa comparten el pedido (CA-012-01)',
    () async {
      final a = await pair();
      final b = await pair();
      final luis = await client.signIn(a, '4444');
      final ana = await client.signIn(b, '1111');

      final results = await Future.wait([
        client.openTable(a, luis, '4'),
        client.openTable(b, ana, '4'),
      ]);
      expect(results[0].id, results[1].id);

      // Cambia de mesa y la 4 queda libre.
      final moved = await client.moveTable(a, luis, results[0].id, '7');
      expect(moved.tableLabel, '7');
      await expectLater(
        client.moveTable(b, ana, (await client.openTable(b, ana, '4')).id, '7'),
        throwsA(isA<LanRejected>()),
      );
    },
  );

  test(
    'el mesero no anula lo enviado; quita lo que no ha salido (RF-012-04)',
    () async {
      final link = await pair();
      final luis = await client.signIn(link, '4444');
      var order = await client.openTable(link, luis, '4');
      for (var i = 0; i < 2; i++) {
        order = await client.addItem(
          link,
          luis,
          orderId: order.id,
          productId: '01JF0000000000000000000012',
          quantity: 1,
          optionIds: const [],
        );
        if (i == 0) {
          order = await client.send(link, luis, order.id);
        }
      }
      final sentLine = order.lines.firstWhere((l) => l.sent);
      final unsent = order.lines.firstWhere((l) => !l.sent);
      await expectLater(
        client.removeItem(link, luis, orderId: order.id, itemId: sentLine.id),
        throwsA(isA<LanRejected>().having((e) => e.code, 'code', 'order')),
      );
      order = await client.removeItem(
        link,
        luis,
        orderId: order.id,
        itemId: unsent.id,
      );
      expect(order.lines, hasLength(1));
    },
  );

  test('sin llave, con codigo vencido o equipo quitado no hay nada (RNF-011-02, CA-011-02)', () async {
    final fake = WaiterLink(
      host: host,
      deviceId: 'x',
      key: 'y',
      merchantName: '',
      registerName: '',
    );
    await expectLater(
      client.signIn(fake, '4444'),
      throwsA(
        isA<LanRejected>().having((e) => e.deviceRevoked, 'revoked', isTrue),
      ),
    );

    registry.startPairing(staffId: owner.id);
    now = now.add(const Duration(minutes: 11));
    await expectLater(
      client.pair(host: host, code: '000000', name: 'x'),
      throwsA(isA<LanRejected>().having((e) => e.code, 'code', 'pairing')),
    );

    // Cinco codigos errados y el codigo deja de servir.
    final good = registry.startPairing(staffId: owner.id).code;
    final wrong = good == '000000' ? '111111' : '000000';
    for (var i = 0; i < DeviceRegistry.maxCodeAttempts; i++) {
      await expectLater(
        client.pair(host: host, code: wrong, name: 'x'),
        throwsA(isA<LanRejected>()),
      );
    }
    await expectLater(
      client.pair(host: host, code: good, name: 'x'),
      throwsA(isA<LanRejected>()),
    );

    final link = await pair();
    final luis = await client.signIn(link, '4444');
    expect(registry.connected(), 1);
    await registry.remove(link.deviceId);
    api.forget(link.deviceId);
    await expectLater(
      client.state(link, luis),
      throwsA(
        isA<LanRejected>().having((e) => e.deviceRevoked, 'revoked', isTrue),
      ),
    );
  });

  test(
    'PIN errado, cocina sin acceso, sesion vencida y caja apagada (RF-012-08)',
    () async {
      final link = await pair();
      await expectLater(
        client.signIn(link, '9999'),
        throwsA(
          isA<LanRejected>().having((e) => e.code, 'code', 'pin_rejected'),
        ),
      );
      await expectLater(
        client.signIn(link, '3333'),
        throwsA(isA<LanRejected>().having((e) => e.code, 'code', 'role')),
      );
      final luis = await client.signIn(link, '4444');
      now = now.add(const Duration(hours: 13));
      await expectLater(
        client.state(link, luis),
        throwsA(
          isA<LanRejected>().having((e) => e.sessionExpired, 'expired', isTrue),
        ),
      );
      final again = await client.signIn(link, '4444');
      await expectLater(
        client.addItem(
          link,
          again,
          orderId: (await client.openTable(link, again, '4')).id,
          productId: 'no-existe',
          quantity: 1,
          optionIds: const [],
        ),
        throwsA(isA<LanRejected>()),
      );

      await server.stop();
      await expectLater(
        client.state(link, again),
        throwsA(isA<LanUnavailable>()),
      );
    },
  );

  test('acepta la direccion con o sin puerto', () {
    expect(
      LanClient.base('192.168.1.20').toString(),
      'http://192.168.1.20:8787',
    );
    expect(
      LanClient.base('http://10.0.0.5:9000').toString(),
      'http://10.0.0.5:9000',
    );
  });

  test(
    'el celular con la SIM pasa los SMS de pago sin PIN (RF-014-05)',
    () async {
      final link = await pair();
      final config = await client.brebConfig(link);
      expect(config?.senders, ['85954']);
      // La llave y el QR no viajan al celular.
      expect(config?.key, isNull);

      final sms = BrebSms(
        sender: '85954',
        amount: 58000,
        receivedAt: now,
        reference: '5432',
      );
      expect(await client.forwardSms(link, sms), isTrue);
      expect(
        await client.forwardSms(
          link,
          BrebSms(sender: '+57 85954', amount: 1000, receivedAt: now),
        ),
        isFalse,
      );
      expect(smsIn.map((s) => s.sender), ['85954', '5785954']);
      expect(smsIn.first.reference, '5432');

      await expectLater(
        client.forwardSms(
          link,
          BrebSms(sender: '85954', amount: 0, receivedAt: now),
        ),
        throwsA(isA<LanRejected>()),
      );
      await registry.remove(link.deviceId);
      await expectLater(
        client.forwardSms(link, sms),
        throwsA(
          isA<LanRejected>().having((e) => e.deviceRevoked, 'revoked', isTrue),
        ),
      );
      expect(smsIn, hasLength(2));
    },
  );
}
