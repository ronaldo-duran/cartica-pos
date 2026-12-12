import 'dart:convert';

import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/shift/shift_repository.dart';
import 'package:cartica_pos/src/money/payment_method.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

class FakeLedger implements SalesLedger {
  Map<PaymentMethod, int> sales = {};
  int open = 0;

  @override
  Future<Map<PaymentMethod, int>> salesByMethod(String shiftId) async => sales;

  @override
  Future<int> openOrders(String shiftId) async => open;

  @override
  Future<void> onShiftOpened(String shiftId) async {}
}

const cashier = Staff(id: 'S1', name: 'Ana', role: 'cashier', pinHash: '');
const owner = Staff(id: 'S0', name: 'Dueno', role: 'owner', pinHash: '');
const cook = Staff(id: 'S2', name: 'Luis', role: 'kitchen', pinHash: '');

void main() {
  late AppDatabase db;
  late FakeLedger ledger;
  late ShiftRepository shifts;

  setUp(() {
    db = memoryDatabase();
    ledger = FakeLedger();
    shifts = ShiftRepository(
      db,
      EventRecorder(db, clock: () => DateTime.utc(2026, 12, 11, 13)),
      sales: ledger,
    );
  });

  tearDown(() => db.close());

  Future<List<OutboxData>> events() =>
      (db.select(db.outbox)..orderBy([(o) => OrderingTerm.asc(o.ulid)])).get();

  test('cuadra el turno del criterio CA-006-01', () async {
    final shift = await shifts.open(staff: cashier, openingCash: 50000);
    ledger.sales = {PaymentMethod.cash: 120000, PaymentMethod.transfer: 80000};
    await shifts.moveCash(
      staff: cashier,
      direction: CashDirection.cashOut,
      amount: 10000,
      reason: 'Proveedor',
    );

    final closing = await shifts.close(
      staff: cashier,
      counted: {PaymentMethod.cash: 158000, PaymentMethod.transfer: 80000},
    );

    expect(closing.summary.expected(PaymentMethod.cash), 160000);
    expect(closing.difference(PaymentMethod.cash), -2000);
    expect(closing.summary.expected(PaymentMethod.transfer), 80000);
    expect(closing.difference(PaymentMethod.transfer), 0);
    expect(closing.difference(PaymentMethod.card), 0);
    expect(closing.summary.totalSales, 200000);
    expect(await shifts.current(), isNull);

    final recorded = await events();
    expect(recorded.map((e) => e.type), [
      eventShiftOpened,
      eventCashMoved,
      eventShiftClosed,
    ]);
    final closed = jsonDecode(recorded.last.payload) as Map<String, Object?>;
    expect(closed['shift_id'], shift.id);
    expect(closed['counted'], {
      'cash': 158000,
      'transfer': 80000,
      'card': 0,
      'breb': 0,
    });
    expect(closed['expected'], {
      'cash': 160000,
      'transfer': 80000,
      'card': 0,
      'breb': 0,
    });
    expect(recorded.every((e) => e.staffId == 'S1'), isTrue);
  });

  test('las entradas suman al efectivo esperado', () async {
    final shift = await shifts.open(staff: owner, openingCash: 0);
    await shifts.moveCash(
      staff: owner,
      direction: CashDirection.cashIn,
      amount: 20000,
      reason: 'Sencillo',
    );

    final summary = await shifts.summary(shift.id);
    expect(summary.expected(PaymentMethod.cash), 20000);
    final moved =
        jsonDecode((await events()).last.payload) as Map<String, Object?>;
    expect(moved['direction'], 'in');
    expect(moved['amount'], 20000);
  });

  test('un solo turno abierto por caja (RF-006-02)', () async {
    await shifts.open(staff: cashier, openingCash: 0);
    await expectLater(
      shifts.open(staff: owner, openingCash: 0),
      throwsA(isA<ShiftException>()),
    );
  });

  test('un turno cerrado no se reabre: se abre uno nuevo', () async {
    final first = await shifts.open(staff: cashier, openingCash: 0);
    await shifts.close(staff: cashier, counted: const {});
    final second = await shifts.open(staff: cashier, openingCash: 1000);

    expect(second.id, isNot(first.id));
    expect((await shifts.current())?.id, second.id);
  });

  test('no cierra con pedidos abiertos (CA-006-03)', () async {
    await shifts.open(staff: cashier, openingCash: 0);
    ledger.open = 2;

    await expectLater(
      shifts.close(staff: cashier, counted: const {}),
      throwsA(
        isA<ShiftException>().having(
          (e) => e.message,
          'mensaje',
          contains('2 pedidos abiertos'),
        ),
      ),
    );
    ledger.open = 1;
    await expectLater(
      shifts.close(staff: cashier, counted: const {}),
      throwsA(
        isA<ShiftException>().having(
          (e) => e.message,
          'm',
          contains('1 pedido abierto'),
        ),
      ),
    );
    expect(await shifts.current(), isNotNull);
  });

  test('valida valores, motivo, rol y turno abierto', () async {
    await expectLater(
      shifts.moveCash(
        staff: cashier,
        direction: CashDirection.cashOut,
        amount: 100,
        reason: 'x',
      ),
      throwsA(isA<ShiftException>()),
    );
    await expectLater(
      shifts.open(staff: cashier, openingCash: -1),
      throwsA(isA<ShiftException>()),
    );
    await expectLater(
      shifts.open(staff: cook, openingCash: 0),
      throwsA(isA<ShiftException>()),
    );
    await shifts.open(staff: cashier, openingCash: 0);
    for (final (amount, reason) in [(0, 'x'), (100, '  ')]) {
      await expectLater(
        shifts.moveCash(
          staff: cashier,
          direction: CashDirection.cashOut,
          amount: amount,
          reason: reason,
        ),
        throwsA(isA<ShiftException>()),
      );
    }
    await expectLater(
      shifts.close(staff: cashier, counted: {PaymentMethod.cash: -5}),
      throwsA(isA<ShiftException>()),
    );
    expect(const ShiftException('x').toString(), 'x');
  });

  test('sin ventas conectadas el libro esta vacio', () async {
    const ledger = NoSales();
    expect(await ledger.salesByMethod('x'), isEmpty);
    expect(await ledger.openOrders('x'), 0);
    await ledger.onShiftOpened('x');
  });
}
