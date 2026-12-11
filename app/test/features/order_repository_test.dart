import 'dart:convert';
import 'dart:io';

import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/shift/shift_repository.dart';
import 'package:cartica_pos/src/money/payment_method.dart';
import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

const owner = Staff(id: 'S0', name: 'Dueno', role: 'owner', pinHash: '');
const cashier = Staff(id: 'S1', name: 'Ana', role: 'cashier', pinHash: '');
const cook = Staff(id: 'S2', name: 'Luis', role: 'kitchen', pinHash: '');

const salsas = MenuModifierGroup(
  id: 'G1',
  name: 'Salsas',
  minChoices: 1,
  maxChoices: 2,
  options: [
    MenuOption(id: 'O1', name: 'Aji', price: 0),
    MenuOption(id: 'O2', name: 'Rosada', price: 0),
    MenuOption(id: 'O3', name: 'Queso', price: 1500),
  ],
);

const empanada = MenuProduct(
  id: 'P1',
  name: 'Empanada',
  price: 2500,
  isSoldOut: false,
  stationId: 'ST1',
  modifierGroups: [salsas],
);

const gaseosa = MenuProduct(
  id: 'P2',
  name: 'Gaseosa',
  price: 4000,
  isSoldOut: false,
  stationId: null,
  modifierGroups: [],
);

/// Una caja con su base, comercio y turno.
class Till {
  Till(this.db, {this.prefix = 'C1'}) {
    recorder = EventRecorder(db, clock: () => DateTime.utc(2026, 12, 11, 18));
    orders = OrderRepository(db, recorder, LocalStore(db));
    shifts = ShiftRepository(db, recorder, sales: OrderSalesLedger(db, orders));
  }

  final AppDatabase db;
  final String prefix;
  late final EventRecorder recorder;
  late final OrderRepository orders;
  late final ShiftRepository shifts;

  Future<void> setUp({int base = 50000}) async {
    final json = bootstrapJson();
    (json['register']! as Map<String, Object?>)['prefix'] = prefix;
    await LocalStore(db)
        .saveBootstrap(BootstrapDto.fromJson(json), now: DateTime.utc(2026));
    await shifts.open(staff: cashier, openingCash: base);
  }

  Future<List<String>> eventTypes() async => [
    for (final e in await (db.select(
      db.outbox,
    )..orderBy([(o) => OrderingTerm.asc(o.ulid)])).get())
      e.type,
  ];

  Future<Map<String, Object?>> lastPayload(String type) async {
    final rows =
        await (db.select(db.outbox)
              ..where((o) => o.type.equals(type))
              ..orderBy([(o) => OrderingTerm.desc(o.ulid)]))
            .get();
    return jsonDecode(rows.first.payload) as Map<String, Object?>;
  }
}

void main() {
  late AppDatabase db;
  late Till till;

  setUp(() async {
    db = memoryDatabase();
    till = Till(db);
    await till.setUp();
  });

  tearDown(() => db.close());

  test('dos cajas sin internet no repiten numeros (CA-003-01)', () async {
    final other = memoryDatabase();
    addTearDown(other.close);
    final c2 = Till(other, prefix: 'C2');
    await c2.setUp();

    final c1Numbers = <String>[];
    final c2Numbers = <String>[];
    for (var i = 0; i < 10; i++) {
      c1Numbers.add(
        (await till.orders.create(
          staff: cashier,
          kind: OrderKind.counter,
        )).number,
      );
      c2Numbers.add(
        (await c2.orders.create(
          staff: cashier,
          kind: OrderKind.takeout,
        )).number,
      );
    }

    expect(c1Numbers.first, 'C1-0001');
    expect(c1Numbers.last, 'C1-0010');
    expect(c2Numbers.first, 'C2-0001');
    expect(c2Numbers.last, 'C2-0010');
  });

  test('arma, envia y cobra un pedido mixto (CA-003-02)', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.table,
      tableLabel: ' 4 ',
    );
    expect(order.title, 'Mesa 4');
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: empanada,
      quantity: 4,
      optionIds: ['O1', 'O3'],
      note: ' bien doradas ',
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
      quantity: 2,
    );
    final view = await till.orders.get(order.id);
    expect(view.subtotal, 4 * 4000 + 2 * 4000);
    expect(view.lines.first.note, 'bien doradas');
    expect(view.lines.first.modifiers.map((m) => m.name), ['Aji', 'Queso']);

    expect(await till.orders.send(staff: cashier, orderId: order.id), 1);
    expect(await till.orders.send(staff: cashier, orderId: order.id), isNull);
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: empanada,
      optionIds: ['O2'],
    );
    // 24.000 + 2.500 + 11.500 de domicilio no aplica: 26.500 + otra.
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
      quantity: 3,
    );
    final before = await till.orders.get(order.id);
    expect(before.total, 38500);
    expect(before.lines.where((l) => l.batch == 2), hasLength(2));

    final settlement = await till.orders.pay(
      staff: cashier,
      orderId: order.id,
      transfer: 20500,
      cashTendered: 50000,
    );
    expect(settlement.cash, 18000);
    expect(settlement.change, 32000);

    final paid = await till.orders.get(order.id);
    expect(paid.status, OrderStatus.paid);
    expect(paid.hasUnsent, isFalse);
    expect(await till.eventTypes(), [
      'shift.opened',
      'order.created',
      'order.item_added',
      'order.item_added',
      'order.sent',
      'order.item_added',
      'order.item_added',
      'order.sent',
      'order.paid',
    ]);
    final payload = await till.lastPayload(eventOrderPaid);
    expect(payload['payments'], [
      {'method': 'cash', 'amount': 18000},
      {'method': 'transfer', 'amount': 20500},
    ]);
    expect(payload['change'], 32000);

    final summary = await till.shifts.summary(paid.shiftId!);
    expect(summary.sales[PaymentMethod.cash], 18000);
    expect(summary.expected(PaymentMethod.cash), 68000);
    expect(summary.expected(PaymentMethod.transfer), 20500);
  });

  test('valida los adicionales (CA-003-03)', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    for (final (ids, message) in [
      (<String>[], 'al menos 1'),
      (['O1', 'O2', 'O3'], 'maximo 2'),
      (['O1', 'O1'], 'repetido'),
      (['O1', 'X9'], 'no es de este producto'),
    ]) {
      await expectLater(
        till.orders.addItem(
          staff: cashier,
          orderId: order.id,
          product: empanada,
          optionIds: ids,
        ),
        throwsA(
          isA<OrderException>().having(
            (e) => e.message,
            'm',
            contains(message),
          ),
        ),
      );
    }
    expect((await till.orders.get(order.id)).lines, isEmpty);
  });

  test('recupera la mesa despues de un cierre de golpe (CA-003-04)', () async {
    final dir = await Directory.systemTemp.createTemp('pos');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/caja.sqlite');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

    final first = AppDatabase(NativeDatabase(file));
    final t1 = Till(first);
    await t1.setUp();
    final order = await t1.orders.create(
      staff: cashier,
      kind: OrderKind.table,
      tableLabel: '7',
    );
    for (var i = 0; i < 3; i++) {
      await t1.orders.addItem(
        staff: cashier,
        orderId: order.id,
        product: gaseosa,
      );
    }
    await first.close();

    final second = AppDatabase(NativeDatabase(file));
    addTearDown(second.close);
    final open = await Till(second).orders.openOrders();
    expect(open.single.title, 'Mesa 7');
    expect(open.single.lines, hasLength(3));
  });

  test('quitar antes de enviar no pide motivo; despues si', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );
    var lines = (await till.orders.get(order.id)).lines;
    await till.orders.removeItem(staff: cashier, itemId: lines.single.id);
    expect((await till.orders.get(order.id)).lines, isEmpty);
    expect((await till.lastPayload(eventItemRemoved))['was_sent'], isFalse);

    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );
    await till.orders.send(staff: cashier, orderId: order.id);
    lines = (await till.orders.get(order.id)).lines;
    await expectLater(
      till.orders.removeItem(staff: cashier, itemId: lines.single.id),
      throwsA(isA<OrderException>()),
    );
    await till.orders.removeItem(
      staff: cashier,
      itemId: lines.single.id,
      reason: 'Se equivoco de sabor',
    );
    final removed = await till.lastPayload(eventItemRemoved);
    expect(removed['was_sent'], isTrue);
    expect(removed['reason'], 'Se equivoco de sabor');
    await expectLater(
      till.orders.removeItem(staff: cashier, itemId: lines.single.id),
      throwsA(isA<OrderException>()),
    );
  });

  test('anular un cobrado baja el efectivo esperado (CA-006-02)', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
      quantity: 5,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: empanada,
      optionIds: ['O1'],
      quantity: 2,
    );
    await till.orders.pay(
      staff: cashier,
      orderId: order.id,
      cashTendered: 25000,
    );
    final shiftId = (await till.shifts.current())!.id;
    expect(
      (await till.shifts.summary(shiftId)).expected(PaymentMethod.cash),
      75000,
    );
    expect(await till.orders.paidInShift(shiftId), hasLength(1));

    await expectLater(
      till.orders.voidOrder(
        staff: cashier,
        orderId: order.id,
        reason: 'cliente se fue',
      ),
      throwsA(isA<OrderException>()),
    );
    await till.orders.voidOrder(
      staff: owner,
      orderId: order.id,
      reason: 'cliente se fue',
    );

    final voided = await till.orders.get(order.id);
    expect(voided.status, OrderStatus.voided);
    expect(voided.voidReason, 'cliente se fue');
    expect(
      (await till.shifts.summary(shiftId)).expected(PaymentMethod.cash),
      50000,
    );
    expect((await till.lastPayload(eventOrderVoided))['was_paid'], isTrue);
    await expectLater(
      till.orders.voidOrder(staff: owner, orderId: order.id, reason: 'x'),
      throwsA(isA<OrderException>()),
    );
  });

  test('el cajero anula un pedido abierto con motivo', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await expectLater(
      till.orders.voidOrder(staff: cashier, orderId: order.id, reason: ' '),
      throwsA(isA<OrderException>()),
    );
    await till.orders.voidOrder(
      staff: cashier,
      orderId: order.id,
      reason: 'Repetido',
    );
    expect(await till.orders.openOrders(), isEmpty);
    await expectLater(
      till.orders.addItem(staff: cashier, orderId: order.id, product: gaseosa),
      throwsA(isA<OrderException>()),
    );
  });

  test('descuento solo del dueno, con motivo', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
      quantity: 5,
    );
    await expectLater(
      till.orders.applyDiscount(
        staff: cashier,
        orderId: order.id,
        kind: DiscountKind.percent,
        value: 10,
        reason: 'Cliente frecuente',
      ),
      throwsA(isA<OrderException>()),
    );
    for (final (kind, value, reason) in [
      (DiscountKind.percent, 10, ' '),
      (DiscountKind.percent, 101, 'x'),
      (DiscountKind.amount, 0, 'x'),
    ]) {
      await expectLater(
        till.orders.applyDiscount(
          staff: owner,
          orderId: order.id,
          kind: kind,
          value: value,
          reason: reason,
        ),
        throwsA(isA<OrderException>()),
      );
    }
    await till.orders.applyDiscount(
      staff: owner,
      orderId: order.id,
      kind: DiscountKind.percent,
      value: 10,
      reason: 'Cliente frecuente',
    );

    final view = await till.orders.get(order.id);
    expect(view.discount, 2000);
    expect(view.total, 18000);
    expect(view.discountReason, 'Cliente frecuente');
    expect((await till.lastPayload(eventDiscountApplied))['amount'], 2000);
  });

  test('domicilio con datos del cliente y valor del domicilio', () async {
    await expectLater(
      till.orders.create(
        staff: cashier,
        kind: OrderKind.delivery,
        customerName: 'Ana',
      ),
      throwsA(isA<OrderException>()),
    );
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.delivery,
      customerName: 'Ana',
      customerPhone: '3001234567',
      customerAddress: 'Calle 5 # 3-20',
      deliveryFee: 3000,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );

    final view = await till.orders.get(order.id);
    expect(view.title, 'Domicilio Ana');
    expect(view.total, 7000);
    expect(view.customerAddress, 'Calle 5 # 3-20');
    final created = await till.lastPayload(eventOrderCreated);
    expect(created['customer'], {
      'name': 'Ana',
      'phone': '3001234567',
      'address': 'Calle 5 # 3-20',
    });
    await expectLater(
      till.orders.create(
        staff: cashier,
        kind: OrderKind.counter,
        deliveryFee: 1000,
      ),
      throwsA(isA<OrderException>()),
    );
  });

  test('una mesa no tiene dos pedidos abiertos', () async {
    await till.orders.create(
      staff: cashier,
      kind: OrderKind.table,
      tableLabel: '2',
    );
    await expectLater(
      till.orders.create(
        staff: cashier,
        kind: OrderKind.table,
        tableLabel: '2',
      ),
      throwsA(isA<OrderException>()),
    );
    await expectLater(
      till.orders.create(staff: cashier, kind: OrderKind.table, tableLabel: ''),
      throwsA(isA<OrderException>()),
    );
  });

  test(
    'mesas abiertas bloquean el cierre o pasan al siguiente turno',
    () async {
      final shift = (await till.shifts.current())!;
      final order = await till.orders.create(
        staff: cashier,
        kind: OrderKind.table,
        tableLabel: '1',
      );
      await expectLater(
        till.shifts.close(staff: cashier, counted: const {}),
        throwsA(isA<ShiftException>()),
      );

      expect(await till.orders.carryOver(staff: cashier, shiftId: shift.id), 1);
      await till.shifts.close(staff: cashier, counted: const {});
      expect((await till.orders.get(order.id)).shiftId, isNull);

      final next = await till.shifts.open(staff: cashier, openingCash: 0);
      expect((await till.orders.get(order.id)).shiftId, next.id);
      expect(await till.eventTypes(), contains(eventOrderCarriedOver));
    },
  );

  test('sin turno no se vende ni se cobra', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );
    await till.orders.carryOver(
      staff: cashier,
      shiftId: (await till.shifts.current())!.id,
    );
    await till.shifts.close(staff: cashier, counted: const {});

    await expectLater(
      till.orders.create(staff: cashier, kind: OrderKind.counter),
      throwsA(
        isA<OrderException>().having((e) => e.message, 'm', contains('turno')),
      ),
    );
    await expectLater(
      till.orders.pay(staff: cashier, orderId: order.id, cashTendered: 4000),
      throwsA(isA<OrderException>()),
    );
  });

  test('reglas de rol, agotado, cantidad y pedido vacio', () async {
    await expectLater(
      till.orders.create(staff: cook, kind: OrderKind.counter),
      throwsA(isA<OrderException>()),
    );
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await expectLater(
      till.orders.pay(staff: cashier, orderId: order.id),
      throwsA(isA<OrderException>()),
    );
    await expectLater(
      till.orders.pay(staff: cook, orderId: order.id),
      throwsA(isA<OrderException>()),
    );
    const soldOut = MenuProduct(
      id: 'P9',
      name: 'Pastel',
      price: 1,
      isSoldOut: true,
      stationId: null,
      modifierGroups: [],
    );
    await expectLater(
      till.orders.addItem(staff: cashier, orderId: order.id, product: soldOut),
      throwsA(isA<OrderException>()),
    );
    await expectLater(
      till.orders.addItem(
        staff: cashier,
        orderId: order.id,
        product: gaseosa,
        quantity: 0,
      ),
      throwsA(isA<OrderException>()),
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );
    await expectLater(
      till.orders.pay(staff: cashier, orderId: order.id, cashTendered: 100),
      throwsA(isA<OrderException>()),
    );
    await expectLater(till.orders.get('nada'), throwsA(isA<OrderException>()));
    await expectLater(
      till.orders.send(staff: cashier, orderId: 'nada'),
      throwsA(isA<OrderException>()),
    );
    expect(const OrderException('x').toString(), 'x');
  });

  test('sin caja vinculada no crea pedidos', () async {
    final bare = memoryDatabase();
    addTearDown(bare.close);
    await expectLater(
      Till(bare).orders.create(staff: cashier, kind: OrderKind.counter),
      throwsA(isA<OrderException>()),
    );
  });
}
