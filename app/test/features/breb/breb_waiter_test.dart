import 'dart:convert';

import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/breb/breb_waiter.dart';
import 'package:cartica_pos/src/features/breb/sms_inbox.dart';
import 'package:cartica_pos/src/features/breb/sms_parser.dart';
import 'package:cartica_pos/src/features/breb/sms_reader.dart';
import 'package:cartica_pos/src/features/lan/lan_client.dart';
import 'package:cartica_pos/src/features/lan/principal_controller.dart';
import 'package:cartica_pos/src/features/lan/waiter_link_store.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/features/session/session_controller.dart';
import 'package:cartica_pos/src/money/payment_method.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

const cashier = Staff(
  id: '01JF0000000000000000000002',
  name: 'Ana',
  role: 'owner',
  pinHash: '',
);

const arepa = MenuProduct(
  id: 'P1',
  name: 'Arepa',
  price: 29000,
  isSoldOut: false,
  stationId: null,
  modifierGroups: [],
);

/// SMS de prueba que el lector recibe sin Android.
class FakeInbox implements SmsInbox {
  bool allow = true;
  bool asked = false;

  @override
  bool get supported => true;

  @override
  Future<bool> granted() async => allow;

  @override
  Future<bool> request() async {
    asked = true;
    return allow;
  }

  @override
  Stream<RawSms> get messages => const Stream.empty();
}

/// Cobro Bre-B que espera el SMS del banco (RF-014-02 a RF-014-04).
void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late FakeInbox inbox;
  var now = DateTime.utc(2026, 12, 11, 18);

  setUp(() async {
    now = DateTime.utc(2026, 12, 11, 18);
    db = memoryDatabase();
    inbox = FakeInbox();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
        smsInboxProvider.overrideWithValue(inbox),
      ],
    );
    await LocalStore(db)
        .saveBootstrap(BootstrapDto.fromJson(bootstrapJson()), now: now);
    await container
        .read(menuRepositoryProvider)
        .apply(MenuDto.fromJson(contractExample('menu')));
    await container
        .read(shiftRepositoryProvider)
        .open(staff: cashier, openingCash: 0);
  });

  tearDown(() async {
    await container.read(brebWaiterProvider.notifier).printed;
    container.dispose();
    await db.close();
  });

  Future<OrderView> table(String label, {int arepas = 2}) async {
    final orders = container.read(orderRepositoryProvider);
    final order = await orders.create(
      staff: cashier,
      kind: OrderKind.table,
      tableLabel: label,
    );
    await orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: arepa,
      quantity: arepas,
    );
    return orders.get(order.id);
  }

  BrebSms sms(int amount, {Duration after = const Duration(seconds: 40)}) =>
      BrebSms(
        sender: '85954',
        amount: amount,
        receivedAt: now.add(after),
        reference: '5432',
      );

  BrebWaiter waiter() => container.read(brebWaiterProvider.notifier);

  group('BrebMatcher', () {
    BrebWait wait(String id, int amount, DateTime at) => BrebWait(
      id: id,
      orderId: id,
      orderNumber: id,
      amount: amount,
      startedAt: at,
      staff: cashier,
    );

    test('mismo valor, despues de empezar y dentro de 15 minutos', () {
      final w = wait('A', 58000, now);
      expect(BrebMatcher.match([w], sms(58000))?.wait.id, 'A');
      expect(BrebMatcher.match([w], sms(57000)), isNull);
      // Un minuto de diferencia de relojes se acepta; mas no.
      expect(
        BrebMatcher.match([w], sms(58000, after: const Duration(seconds: -50))),
        isNotNull,
      );
      expect(
        BrebMatcher.match([w], sms(58000, after: const Duration(minutes: -2))),
        isNull,
      );
      expect(
        BrebMatcher.match([w], sms(58000, after: const Duration(minutes: 16))),
        isNull,
      );
      expect(
        BrebMatcher.expired(w, now.add(const Duration(minutes: 16))),
        isTrue,
      );
    });

    test('con dos esperando el mismo valor gana el mas antiguo y se marca (RF-014-03)', () {
      final found = BrebMatcher.match([
        wait('B', 58000, now.add(const Duration(seconds: 10))),
        wait('A', 58000, now),
        wait('C', 9000, now),
      ], sms(58000))!;
      expect(found.wait.id, 'A');
      expect(found.ambiguous, isTrue);
    });
  });

  test('el SMS confirma, cobra y deja la marca de SMS (CA-014-01)', () async {
    final order = await table('4');
    final w = waiter().start(
      staff: cashier,
      order: order,
      amount: 50000,
      cashTendered: 10000,
    );
    expect(
      container.read(brebWaiterProvider).single.status,
      BrebWaitStatus.waiting,
    );

    // Otro valor no confirma nada.
    expect(await waiter().receive(sms(49000)), isNull);
    final paid = await waiter().receive(sms(50000));
    expect(paid?.id, w.id);
    expect(paid?.bySms, isTrue);
    expect(paid?.ambiguous, isFalse);

    final view = await container.read(orderRepositoryProvider).get(order.id);
    expect(view.status, OrderStatus.paid);
    final rows = await db.select(db.payments).get();
    final breb = rows.singleWhere((p) => p.method == PaymentMethod.breb.name);
    expect(breb.amount, 50000);
    expect(breb.confirmation, 'sms');
    expect(breb.smsSender, '85954');
    expect(breb.smsReference, '5432');
    expect(rows.singleWhere((p) => p.method == 'cash').amount, 8000);

    // El mismo SMS no confirma un segundo cobro, ni en memoria ni guardado.
    final other = await table('5');
    waiter().start(staff: cashier, order: other, amount: 50000);
    expect(await waiter().receive(sms(50000)), isNull);
    expect(
      await container.read(orderRepositoryProvider).smsAlreadyUsed(sms(50000)),
      isTrue,
    );

    final split = await brebSplit(db, view.shiftId!);
    expect(split, (sms: 1, manual: 0));
  });

  test('confirmar a mano y cancelar (RF-014-04, RNF-014-02)', () async {
    final order = await table('4');
    final w = waiter().start(staff: cashier, order: order, amount: 58000);
    final paid = await waiter().confirmManually(w.id);
    expect(paid?.status, BrebWaitStatus.paid);
    expect(paid?.bySms, isFalse);
    // Confirmar dos veces no cobra dos veces.
    expect((await waiter().confirmManually(w.id))?.status, BrebWaitStatus.paid);
    final row = (await db.select(db.payments).get()).single;
    expect(row.confirmation, 'manual');
    expect(row.smsSender, isNull);

    final again = await table('5');
    final w2 = waiter().start(staff: cashier, order: again, amount: 58000);
    waiter().cancel(w2.id);
    expect(container.read(brebWaiterProvider).map((w) => w.id), [w.id]);
    expect(await waiter().receive(sms(58000)), isNull);
    expect(await waiter().confirmManually('no-existe'), isNull);

    final view = await container.read(orderRepositoryProvider).get(order.id);
    expect(await brebSplit(db, view.shiftId!), (sms: 0, manual: 1));
  });

  test('si el pedido ya no se puede cobrar, la espera queda fallida', () async {
    final order = await table('4');
    final w = waiter().start(staff: cashier, order: order, amount: 99999999);
    final failed = await waiter().confirmManually(w.id);
    expect(failed?.status, BrebWaitStatus.failed);
    expect(failed?.message, isNotEmpty);
  });

  test('una nueva espera del mismo pedido reemplaza la anterior', () async {
    final order = await table('4');
    waiter().start(staff: cashier, order: order, amount: 58000);
    final second = waiter().start(staff: cashier, order: order, amount: 50000);
    expect(container.read(brebWaiterProvider).single.id, second.id);
  });

  test(
    'el lector de SMS en la caja confirma con la lista del panel (RF-014-05)',
    () async {
      final reader = container.read(smsReaderProvider.notifier);
      expect(container.read(smsReaderProvider).supported, isTrue);
      expect(await reader.enable(), isTrue);
      expect(inbox.asked, isTrue);
      expect(container.read(smsReaderProvider).enabled, isTrue);

      final order = await table('4');
      final w = waiter().start(staff: cashier, order: order, amount: 58000);
      await reader.handle(
        RawSms(
          sender: '300 123 4567',
          body: r'Recibiste $58.000',
          receivedAt: now.add(const Duration(seconds: 5)),
        ),
      );
      expect(
        container.read(brebWaiterProvider).single.status,
        BrebWaitStatus.waiting,
      );
      await reader.handle(
        RawSms(
          sender: '85954',
          body: r'Recibiste $58.000 por Bre-B. Ref 77881234',
          receivedAt: now.add(const Duration(seconds: 6)),
        ),
      );
      final done = container.read(brebWaiterProvider).single;
      expect(done.id, w.id);
      expect(done.status, BrebWaitStatus.paid);

      await reader.disable();
      expect(container.read(smsReaderProvider).enabled, isFalse);
      // Recuerda el ajuste: apagado no vuelve a escuchar.
      await reader.restore();
      expect(container.read(smsReaderProvider).enabled, isFalse);
    },
  );

  test('sin permiso de SMS no se enciende', () async {
    inbox.allow = false;
    expect(await container.read(smsReaderProvider.notifier).enable(), isFalse);
    expect(container.read(smsReaderProvider).error, contains('permiso'));
  });

  test('en un equipo sin SMS lo dice', () async {
    final windows = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        smsInboxProvider.overrideWithValue(const NoSmsInbox()),
      ],
    );
    addTearDown(windows.dispose);
    expect(windows.read(smsReaderProvider).supported, isFalse);
    expect(await windows.read(smsReaderProvider.notifier).enable(), isFalse);
    expect(windows.read(smsReaderProvider).error, contains('Android'));
    const none = NoSmsInbox();
    expect(await none.granted(), isFalse);
    expect(await none.request(), isFalse);
    expect(await none.messages.isEmpty, isTrue);
  });

  test(
    'la caja principal revisa el remitente de lo que le pasan (RF-014-06)',
    () async {
      final order = await table('4');
      waiter().start(staff: cashier, order: order, amount: 58000);
      final principal = container.read(principalProvider.notifier);
      expect(
        await principal.receiveSms(
          BrebSms(sender: '3001234567', amount: 58000, receivedAt: now),
        ),
        isFalse,
      );
      expect(await principal.receiveSms(sms(58000)), isTrue);
    },
  );

  test(
    'el celular emparejado pasa el SMS a la caja y reintenta si no responde',
    () async {
      final phoneDb = memoryDatabase();
      addTearDown(phoneDb.close);
      final cloud = FakeCloud()
        ..on('/v1/breb', 200, {
          'breb': {
            'senders': ['85954'],
            'phrase': null,
          },
        })
        ..on('/v1/sms', 200, {'matched': true});
      final phone = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(phoneDb),
          smsInboxProvider.overrideWithValue(inbox),
          waiterLinkStoreProvider.overrideWithValue(
            MemoryWaiterLinkStore()
              ..link = const WaiterLink(
                host: '192.168.1.20',
                deviceId: 'D1',
                key: 'K1',
                merchantName: 'Asadero',
                registerName: 'Caja 1',
              ),
          ),
          httpClientProvider.overrideWithValue(cloud.client),
        ],
      );
      addTearDown(phone.dispose);
      final session = await phone.read(sessionProvider.future);
      expect(session, isA<WaiterPaired>());
      final link = (session as WaiterPaired).link;
      final reader = phone.read(smsReaderProvider.notifier);

      // Un SMS que no es de pago no sale del celular.
      await reader.handle(
        RawSms(sender: '85954', body: 'Tu clave es 1234', receivedAt: now),
      );
      expect(cloud.requests.map((r) => r.url.path), ['/v1/breb']);

      await reader.handle(
        RawSms(
          sender: '85954',
          body: r'Recibiste $58.000 de PEPITO. Ref 99991234',
          receivedAt: now,
        ),
      );
      final sent = cloud.requests.last;
      expect(sent.url.path, '/v1/sms');
      expect(sent.headers['x-cartica-device'], 'D1');
      expect(sent.body, isNot(contains('PEPITO')));
      expect((jsonDecode(sent.body) as Map)['amount'], 58000);

      cloud.offline = true;
      await reader.handle(
        RawSms(sender: '85954', body: r'Recibiste $9.000', receivedAt: now),
      );
      expect(phone.read(smsReaderProvider).pending, 1);
      expect(phone.read(smsReaderProvider).error, contains('no responde'));

      cloud.offline = false;
      await reader.flush(link);
      expect(phone.read(smsReaderProvider).pending, 0);
      expect(cloud.requests.last.url.path, '/v1/sms');

      // Si la caja rechaza el SMS, no se queda dando vueltas.
      cloud.on('/v1/sms', 422, {
        'error': 'bad_request',
        'message': 'SMS invalido.',
      });
      await reader.handle(
        RawSms(sender: '85954', body: r'Recibiste $9.000', receivedAt: now),
      );
      expect(phone.read(smsReaderProvider).pending, 0);
      await reader.disable();
    },
  );

  test('sin caja que responda, el celular no puede leer la lista', () async {
    final phoneDb = memoryDatabase();
    addTearDown(phoneDb.close);
    final cloud = FakeCloud()..offline = true;
    final phone = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(phoneDb),
        smsInboxProvider.overrideWithValue(inbox),
        waiterLinkStoreProvider.overrideWithValue(
          MemoryWaiterLinkStore()
            ..link = const WaiterLink(
              host: '192.168.1.20',
              deviceId: 'D1',
              key: 'K1',
              merchantName: 'Asadero',
              registerName: 'Caja 1',
            ),
        ),
        httpClientProvider.overrideWithValue(cloud.client),
      ],
    );
    addTearDown(phone.dispose);
    await phone.read(sessionProvider.future);
    await phone
        .read(smsReaderProvider.notifier)
        .handle(
          RawSms(sender: '85954', body: r'Recibiste $9.000', receivedAt: now),
        );
    expect(phone.read(smsReaderProvider).error, 'La caja no responde.');
    cloud
      ..offline = false
      ..on('/v1/breb', 401, {'error': 'device_revoked', 'message': 'Ya no.'});
    await phone
        .read(smsReaderProvider.notifier)
        .handle(
          RawSms(sender: '85954', body: r'Recibiste $9.000', receivedAt: now),
        );
    expect(phone.read(smsReaderProvider).error, 'Ya no.');
  });
}
