import 'dart:async';

import '../../core/clock.dart';
import '../../data/db/database.dart';
import '../../money/payment_method.dart';
import '../orders/order_repository.dart';
import '../session/local_store.dart';
import 'escpos.dart';
import 'printers.dart';
import 'slips.dart';

/// Lo que no se pudo imprimir, para avisar y reintentar (RF-005-08).
class PrintFailure {
  const PrintFailure(this.printer, this.reason, this.retry);

  final String printer;
  final String reason;
  final Future<List<PrintFailure>> Function() retry;
}

/// Imprime comandas, tickets y la pagina de prueba (spec 005). Nunca lanza:
/// devuelve las fallas para que la caja avise sin perder el pedido.
class PrintService {
  PrintService({
    required this.db,
    required this.printers,
    required this.store,
    PrinterTransport? transport,
    this.clock = systemClock,
  }) : transport = transport ?? SystemPrinterTransport();

  final AppDatabase db;
  final PrinterStore printers;
  final LocalStore store;
  final PrinterTransport transport;
  final Clock clock;

  /// Una comanda por estacion con los items de la tanda (RF-005-04).
  Future<List<PrintFailure>> printBatch(
    OrderView order,
    int batch, {
    bool copy = false,
  }) async {
    final all = await printers.all();
    final stations = {
      for (final s in await db.select(db.stations).get()) s.id: s.name,
    };
    final lines = order.lines.where((l) => l.batch == batch).toList();
    final byStation = <String, List<OrderLine>>{};
    for (final line in lines) {
      final station = line.stationId;
      if (station != null) {
        byStation.putIfAbsent(station, () => []).add(line);
      }
    }

    final failures = <PrintFailure>[];
    for (final entry in byStation.entries) {
      for (final printer in all.where(
        (p) => p.stationIds.contains(entry.key),
      )) {
        final slip = kitchenSlip(
          order: order,
          lines: entry.value,
          station: stations[entry.key] ?? 'Cocina',
          batch: batch,
          at: clock().toLocal(),
          copy: copy,
        );
        failures.addAll(
          await _send(printer, encodeEscPos(slip, widthMm: printer.widthMm)),
        );
      }
    }
    return failures;
  }

  /// Ticket del cliente en las impresoras de tickets (RF-005-05).
  Future<List<PrintFailure>> printReceipt(
    OrderView order, {
    required int cashTendered,
    bool copy = false,
  }) async {
    final info = await store.registerInfo();
    final payments = await _payments(order.id);
    final failures = <PrintFailure>[];
    for (final printer in (await printers.all()).where((p) => p.tickets)) {
      List<int> bytes({bool courier = false}) => encodeEscPos(
        receiptSlip(
          merchantName: info?.merchantName ?? '',
          registerName: info?.registerName ?? '',
          order: order,
          payments: payments,
          cashTendered: cashTendered,
          at: clock().toLocal(),
          widthMm: printer.widthMm,
          copy: copy,
          forCourier: courier,
        ),
        widthMm: printer.widthMm,
        openDrawer: printer.openDrawer && !copy && !courier,
      );
      failures.addAll(await _send(printer, bytes()));
      if (printer.courierCopy && order.customerAddress != null) {
        failures.addAll(await _send(printer, bytes(courier: true)));
      }
    }
    return failures;
  }

  /// Precuenta en las impresoras de tickets cuando piden la cuenta
  /// (RF-012-05). No abre el cajon.
  Future<List<PrintFailure>> printPreBill(OrderView order) async {
    final info = await store.registerInfo();
    final failures = <PrintFailure>[];
    for (final printer in (await printers.all()).where((p) => p.tickets)) {
      final slip = receiptSlip(
        merchantName: info?.merchantName ?? '',
        registerName: info?.registerName ?? '',
        order: order,
        payments: const {},
        cashTendered: 0,
        at: clock().toLocal(),
        widthMm: printer.widthMm,
        preBill: true,
      );
      failures.addAll(
        await _send(printer, encodeEscPos(slip, widthMm: printer.widthMm)),
      );
    }
    return failures;
  }

  Future<List<PrintFailure>> printTest(PrinterConfig printer) => _send(
    printer,
    encodeEscPos(
      testSlip(printerName: printer.name, widthMm: printer.widthMm),
      widthMm: printer.widthMm,
    ),
  );

  /// Texto del ticket, para verlo o copiarlo sin impresora (RF-005-09).
  Future<String> receiptText(
    OrderView order, {
    required int cashTendered,
  }) async {
    final info = await store.registerInfo();
    return slipText(
      receiptSlip(
        merchantName: info?.merchantName ?? '',
        registerName: info?.registerName ?? '',
        order: order,
        payments: await _payments(order.id),
        cashTendered: cashTendered,
        at: clock().toLocal(),
        widthMm: 58,
      ),
      58,
    );
  }

  Future<Map<PaymentMethod, int>> _payments(String orderId) async {
    final rows = await (db.select(
      db.payments,
    )..where((p) => p.orderId.equals(orderId))).get();
    final totals = <PaymentMethod, int>{};
    for (final p in rows) {
      final method = PaymentMethod.values.byName(p.method);
      totals[method] = (totals[method] ?? 0) + p.amount;
    }
    return totals;
  }

  Future<List<PrintFailure>> _send(
    PrinterConfig printer,
    List<int> bytes,
  ) async {
    try {
      await transport.send(printer, bytes);
      return const [];
    } on PrinterUnavailable catch (e) {
      return [
        PrintFailure(printer.name, e.reason, () => _send(printer, bytes)),
      ];
    }
  }
}
