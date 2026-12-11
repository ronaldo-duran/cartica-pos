import 'dart:io';

import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:cartica_pos/src/features/printing/print_service.dart';
import 'package:cartica_pos/src/features/printing/printers.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import '../order_repository_test.dart'
    show Till, cashier, empanada, gaseosa, owner;

/// Impresora de mentira: guarda lo que le llega o falla si esta apagada.
class FakeTransport implements PrinterTransport {
  final sent = <String, List<List<int>>>{};
  final off = <String>{};

  @override
  Future<void> send(PrinterConfig printer, List<int> bytes) async {
    if (off.contains(printer.id)) {
      throw PrinterUnavailable(printer.name, 'apagada');
    }
    sent.putIfAbsent(printer.id, () => []).add(bytes);
  }

  String text(String id, [int index = 0]) =>
      String.fromCharCodes(sent[id]![index]);
}

const kitchen = PrinterConfig(
  id: 'K',
  name: 'Cocina',
  connection: PrinterConnection.network,
  address: '192.168.1.50',
  stationIds: ['ST1'],
);
const bar = PrinterConfig(
  id: 'B',
  name: 'Bar',
  connection: PrinterConnection.network,
  address: '192.168.1.51',
  stationIds: ['ST2'],
);
const counter = PrinterConfig(
  id: 'C',
  name: 'Caja',
  connection: PrinterConnection.windowsShare,
  address: 'POS80',
  tickets: true,
  openDrawer: true,
  courierCopy: true,
);

void main() {
  late AppDatabase db;
  late Till till;
  late FakeTransport transport;
  late PrintService service;
  late PrinterStore store;

  setUp(() async {
    db = memoryDatabase();
    till = Till(db);
    await till.setUp();
    await db
        .into(db.stations)
        .insert(StationsCompanion.insert(id: 'ST1', name: 'Fritos'));
    transport = FakeTransport();
    store = PrinterStore(db);
    for (final p in [kitchen, bar, counter]) {
      await store.save(p);
    }
    service = PrintService(
      db: db,
      printers: store,
      store: LocalStore(db),
      transport: transport,
      clock: () => DateTime.utc(2026, 12, 11, 18),
    );
  });

  tearDown(() => db.close());

  test('guarda, cambia y quita impresoras', () async {
    expect([for (final p in await store.all()) p.id], ['K', 'B', 'C']);
    await store.save(
      const PrinterConfig(
        id: 'K',
        name: 'Cocina 2',
        connection: PrinterConnection.network,
        address: '10.0.0.2',
        widthMm: 58,
      ),
    );
    await store.remove('B');
    final all = await store.all();
    expect([for (final p in all) p.id], ['C', 'K']);
    expect(all.last.name, 'Cocina 2');
    expect(all.last.widthMm, 58);
    expect(all.first.connection, PrinterConnection.windowsShare);
    expect(all.first.openDrawer, isTrue);
  });

  test('cada estacion recibe solo sus items (CA-005-01)', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.table,
      tableLabel: '7',
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: empanada,
      quantity: 3,
      optionIds: ['O1'],
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );
    final batch = await till.orders.send(staff: cashier, orderId: order.id);

    final failures = await service.printBatch(
      await till.orders.get(order.id),
      batch!,
    );
    expect(failures, isEmpty);
    expect(transport.sent.keys, ['K']);
    final slip = transport.text('K');
    expect(slip, contains('FRITOS'));
    expect(slip, contains('MESA 7'));
    expect(slip, contains('3 x Empanada'));
    expect(slip, contains('+ Aji'));
    expect(slip, isNot(contains('Gaseosa')));
  });

  test('con la impresora apagada la venta sigue y se puede reintentar '
      '(CA-005-02)', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.delivery,
      customerName: 'Marta',
      customerPhone: '3001234567',
      customerAddress: 'Calle 5',
      deliveryFee: 3000,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: empanada,
      optionIds: ['O1'],
    );
    transport.off.addAll(['K', 'C']);
    await till.orders.pay(
      staff: cashier,
      orderId: order.id,
      cashTendered: 10000,
    );
    final paid = await till.orders.get(order.id);
    expect(paid.status.name, 'paid');
    expect(paid.cashTendered, 10000);

    final failures = [
      ...await service.printBatch(paid, 1),
      ...await service.printReceipt(paid, cashTendered: 10000),
    ];
    expect([for (final f in failures) f.printer], ['Cocina', 'Caja', 'Caja']);
    expect(failures.first.reason, 'apagada');
    expect(transport.sent, isEmpty);

    transport.off.clear();
    for (final f in failures) {
      expect(await f.retry(), isEmpty);
    }
    expect(transport.sent['K'], hasLength(1));
    expect(transport.sent['C'], hasLength(2));
    final ticket = transport.text('C');
    expect(ticket, contains('Vueltas'));
    expect(ticket, isNot(contains('Cliente:')));
    expect(transport.sent['C']![0], containsAllInOrder([0x1B, 0x70]));
    expect(transport.text('C', 1), contains('Cliente: Marta'));
  });

  test('la copia no abre el cajon y dice COPIA', () async {
    final order = await till.orders.create(
      staff: cashier,
      kind: OrderKind.counter,
    );
    await till.orders.addItem(
      staff: cashier,
      orderId: order.id,
      product: gaseosa,
    );
    await till.orders.pay(staff: owner, orderId: order.id, card: 4000);
    final paid = await till.orders.get(order.id);
    await service.printReceipt(paid, cashTendered: 0, copy: true);
    final bytes = transport.sent['C']!.single;
    expect(String.fromCharCodes(bytes), contains('*** COPIA ***'));
    expect(_has(bytes, [0x1B, 0x70]), isFalse);

    final text = await service.receiptText(paid, cashTendered: 0);
    expect(text, contains('Datafono'));
    expect(text, contains('no es una factura'));
  });

  test('la pagina de prueba avisa si la impresora no responde', () async {
    expect(await service.printTest(counter), isEmpty);
    expect(transport.text('C'), contains('Pagina de prueba'));
    transport.off.add('B');
    final failures = await service.printTest(bar);
    expect(failures.single.printer, 'Bar');
  });

  test('el transporte real reporta una impresora que no existe', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final received = <int>[];
    server.listen((s) => s.listen(received.addAll));
    final transport = SystemPrinterTransport(
      timeout: const Duration(seconds: 2),
    );
    await transport.send(
      PrinterConfig(
        id: 'N',
        name: 'Red',
        connection: PrinterConnection.network,
        address: '127.0.0.1',
        port: server.port,
      ),
      [1, 2, 3],
    );
    await server.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(received, [1, 2, 3]);

    await expectLater(
      transport.send(
        const PrinterConfig(
          id: 'X',
          name: 'Nada',
          connection: PrinterConnection.network,
          address: '127.0.0.1',
          port: 1,
        ),
        [1],
      ),
      throwsA(isA<PrinterUnavailable>()),
    );
    await expectLater(
      transport.send(
        const PrinterConfig(
          id: 'W',
          name: 'USB',
          connection: PrinterConnection.windowsShare,
          address: 'NO-EXISTE',
        ),
        [1],
      ),
      throwsA(isA<PrinterUnavailable>()),
    );
    expect(SystemPrinterTransport(windows: true).windows, isTrue);
  });
}

bool _has(List<int> haystack, List<int> needle) {
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    if (Iterable<int>.generate(needle.length)
        .every((j) => haystack[i + j] == needle[j])) {
      return true;
    }
  }
  return false;
}
