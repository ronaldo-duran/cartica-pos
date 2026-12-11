import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/printing/escpos.dart';
import 'package:cartica_pos/src/features/printing/slips.dart';
import 'package:cartica_pos/src/money/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

OrderLine line(
  String name, {
  int quantity = 1,
  int price = 1000,
  int batch = 1,
  String? note,
  List<ChosenModifier> modifiers = const [],
}) => OrderLine(
  id: name,
  batch: batch,
  productId: name,
  name: name,
  unitPrice: price,
  quantity: quantity,
  modifiers: modifiers,
  note: note,
  stationId: 'ST1',
  sent: true,
);

OrderView order({
  OrderKind kind = OrderKind.table,
  List<OrderLine>? lines,
  int discount = 0,
  int deliveryFee = 0,
}) => OrderView(
  id: 'O1',
  number: 'C1-0042',
  kind: kind,
  status: OrderStatus.paid,
  lines:
      lines ??
      [
        line(
          'Empanada',
          quantity: 4,
          price: 2500,
          note: 'bien doradas',
          modifiers: const [
            ChosenModifier(optionId: 'O3', name: 'Queso', price: 1500),
          ],
        ),
        line('Gaseosa', quantity: 2, price: 4000),
      ],
  discount: discount,
  deliveryFee: deliveryFee,
  createdAt: DateTime.utc(2026, 12, 11, 18),
  shiftId: 'T1',
  tableLabel: '4',
  customerName: kind == OrderKind.delivery ? 'Marta' : null,
  customerPhone: kind == OrderKind.delivery ? '3001234567' : null,
  customerAddress: kind == OrderKind.delivery ? 'Calle 5 # 3-20' : null,
  cashTendered: 50000,
);

void main() {
  final at = DateTime(2026, 12, 11, 13, 5);

  test('columnas por ancho de papel', () {
    expect(columnsFor(58), 32);
    expect(columnsFor(80), 48);
    expect(columnsFor(80, big: true), 24);
    expect(spread('Total', r'$ 1.000', 20), r'Total        $ 1.000');
    expect(spread('Un nombre muy largo', r'$ 1', 10), r'Un nom $ 1');
    expect(spread('x', 'yyyyyyyyyyyy', 5), 'yyyyyyyyyyyy');
  });

  test('la comanda trae mesa, tanda, hora, adicionales y notas', () {
    final view = order();
    final text = slipText(
      kitchenSlip(
        order: view,
        lines: view.lines,
        station: 'Cocina',
        batch: 2,
        at: at,
      ),
      80,
    );
    expect(text, contains('COCINA'));
    expect(text, contains('MESA 4'));
    expect(text, contains('C1-0042  tanda 2  13:05'));
    expect(text, contains('4 x Empanada'));
    expect(text, contains('+ Queso'));
    expect(text, contains('> bien doradas'));
    expect(text, isNot(contains('COPIA')));

    final copy = kitchenSlip(
      order: order(kind: OrderKind.delivery),
      lines: view.lines,
      station: 'Cocina',
      batch: 1,
      at: at,
      copy: true,
    );
    expect(slipText(copy, 58), contains('*** COPIA ***'));
    expect(slipText(copy, 58), contains('DOMICILIO'));
    expect(
      slipText(
        kitchenSlip(
          order: order(kind: OrderKind.counter),
          lines: view.lines,
          station: 'Bar',
          batch: 1,
          at: at,
        ),
        58,
      ),
      contains('MOSTRADOR'),
    );
  });

  test('el ticket suma, muestra vueltas y aclara que no es factura', () {
    final text = slipText(
      receiptSlip(
        merchantName: 'Fritos',
        registerName: 'Caja 1',
        order: order(discount: 2000),
        payments: {PaymentMethod.cash: 20000, PaymentMethod.transfer: 10000},
        cashTendered: 50000,
        at: at,
        widthMm: 80,
      ),
      80,
    );
    expect(text, contains('Fritos'));
    expect(text, contains('C1-0042  11/12/2026 13:05'));
    expect(text, contains('+ Queso \$ 1.500'));
    expect(text, contains('Descuento'));
    expect(text, contains('Efectivo recibido'));
    expect(text, contains('Vueltas'));
    expect(text, contains(r'$ 30.000'));
    expect(text, contains('no es una factura electronica'));
    expect(text, isNot(contains('Cliente:')));
    for (final row in text.split('\n')) {
      expect(row.length, lessThanOrEqualTo(48));
    }
  });

  test('la copia del domiciliario lleva los datos del cliente', () {
    final lines = receiptSlip(
      merchantName: 'Fritos',
      registerName: 'Caja 1',
      order: order(kind: OrderKind.delivery, deliveryFee: 3000),
      payments: {PaymentMethod.card: 30000},
      cashTendered: 0,
      at: at,
      widthMm: 58,
      copy: true,
      forCourier: true,
    );
    final text = slipText(lines, 58);
    expect(text, contains('COPIA DOMICILIARIO'));
    expect(text, contains('Cliente: Marta'));
    expect(text, contains('Dir: Calle 5 # 3-20'));
    expect(text, contains('Domicilio'));
    expect(text, isNot(contains('Vueltas')));
  });

  test('la pagina de prueba llena el ancho', () {
    final text = slipText(testSlip(printerName: 'Caja', widthMm: 58), 58);
    expect(text, contains('32 letras'));
    expect(text, contains('1234567890' * 3));
  });

  group('ESC/POS', () {
    test('reinicia, usa WPC1252, avanza y corta', () {
      final bytes = encodeEscPos(const [SlipLine('Hola')], widthMm: 58);
      expect(bytes.sublist(0, 5), [0x1B, 0x40, 0x1B, 0x74, 16]);
      expect(bytes.sublist(bytes.length - 4), [0x1D, 0x56, 66, 0]);
      expect(_contains(bytes, 'Hola'.codeUnits), isTrue);
      expect(_contains(bytes, [0x1B, 0x70]), isFalse);
    });

    test('tildes en latin1 y lo que no existe como ?', () {
      final bytes = encodeEscPos(
        const [SlipLine('año ñ 😀', big: true, bold: true)],
        widthMm: 80,
        cut: false,
        openDrawer: true,
      );
      expect(_contains(bytes, [0x61, 0xF1, 0x6F]), isTrue);
      expect(_contains(bytes, [0x20, 0x3F]), isTrue);
      expect(_contains(bytes, [0x1D, 0x21, 0x11]), isTrue);
      expect(_contains(bytes, [0x1B, 0x70, 0, 25, 250]), isTrue);
      expect(_contains(bytes, [0x1D, 0x56]), isFalse);
    });

    test('una raya ocupa el ancho', () {
      final bytes = encodeEscPos(const [SlipLine.rule()], widthMm: 80);
      expect(_contains(bytes, List.filled(48, 0x2D)), isTrue);
      expect(_contains(bytes, List.filled(49, 0x2D)), isFalse);
    });
  });
}

bool _contains(List<int> haystack, List<int> needle) {
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) {
      return true;
    }
  }
  return false;
}
