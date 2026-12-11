import 'dart:math';

import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('suma precio, adicionales y cantidad', () {
    const salsa = ChosenModifier(optionId: 'o1', name: 'Queso', price: 1500);
    expect(
      lineTotal(unitPrice: 2500, modifiers: const [salsa, salsa], quantity: 3),
      16500,
    );
  });

  test('cualquier combinacion da un total entero no negativo (RNF-003-03)', () {
    final random = Random(42);
    for (var run = 0; run < 2000; run++) {
      var subtotal = 0;
      for (var i = 0; i < random.nextInt(8); i++) {
        subtotal += lineTotal(
          unitPrice: random.nextInt(200000),
          modifiers: [
            for (var m = 0; m < random.nextInt(4); m++)
              ChosenModifier(
                optionId: '$m',
                name: 'm',
                price: random.nextInt(10000),
              ),
          ],
          quantity: 1 + random.nextInt(99),
        );
      }
      final kind = DiscountKind.values[random.nextInt(2)];
      final discount = discountAmount(
        subtotal: subtotal,
        kind: kind,
        value: kind == DiscountKind.percent
            ? random.nextInt(101)
            : random.nextInt(500000) - 1000,
      );
      final total = orderTotal(
        subtotal: subtotal,
        discount: discount,
        deliveryFee: random.nextInt(20000),
      );

      expect(discount, inInclusiveRange(0, subtotal));
      expect(total, greaterThanOrEqualTo(0));
      expect(total, isA<int>());
    }
  });

  test('el porcentaje redondea hacia abajo', () {
    expect(
      discountAmount(subtotal: 9999, kind: DiscountKind.percent, value: 10),
      999,
    );
    expect(
      discountAmount(subtotal: 5000, kind: DiscountKind.amount, value: 9000),
      5000,
    );
    expect(orderTotal(subtotal: 100, discount: 500, deliveryFee: 0), 0);
  });

  test('pago mixto con vueltas (CA-003-02)', () {
    const s = Settlement(
      total: 38000,
      transfer: 20000,
      card: 0,
      cashTendered: 50000,
    );
    expect(s.cash, 18000);
    expect(s.change, 32000);
    expect(s.problem, isNull);
  });

  test('explica por que no se puede cobrar', () {
    expect(
      const Settlement(
        total: 1000,
        transfer: 2000,
        card: 0,
        cashTendered: 0,
      ).problem,
      contains('pasan del total'),
    );
    expect(
      const Settlement(
        total: 1000,
        transfer: 0,
        card: 0,
        cashTendered: 500,
      ).problem,
      contains('Falta efectivo'),
    );
    expect(
      const Settlement(
        total: 1000,
        transfer: -1,
        card: 0,
        cashTendered: 2000,
      ).problem,
      contains('negativos'),
    );
    expect(
      const Settlement(
        total: 1000,
        transfer: 0,
        card: 1000,
        cashTendered: 0,
      ).cash,
      0,
    );
    expect(
      const Settlement(
        total: 1000,
        transfer: 0,
        card: 1200,
        cashTendered: 0,
      ).cash,
      0,
    );
  });

  test('numera con el prefijo de la caja', () {
    expect(orderNumber('C1', 42), 'C1-0042');
    expect(orderNumber('BAR', 12345), 'BAR-12345');
  });

  test('lee y escribe adicionales', () {
    const m = ChosenModifier(optionId: 'o', name: 'Aji', price: 0);
    final back = ChosenModifier.fromJson(m.toJson());
    expect(back.optionId, 'o');
    expect(back.name, 'Aji');
    expect(back.price, 0);
    expect(OrderKind.delivery.label, 'Domicilio');
  });
}
