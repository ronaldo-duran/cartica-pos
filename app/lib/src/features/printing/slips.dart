/// Texto de la comanda, el ticket y la pagina de prueba (RNF-005-02).
/// Funciones puras: se prueban sin impresora.
library;

import '../../money/cop.dart';
import '../../money/payment_method.dart';
import '../orders/order_math.dart';
import '../orders/order_repository.dart';

enum SlipAlign { left, center }

/// Una linea del papel.
class SlipLine {
  const SlipLine(
    this.text, {
    this.bold = false,
    this.big = false,
    this.align = SlipAlign.left,
  });

  const SlipLine.rule()
    : text = '',
      bold = false,
      big = false,
      align = SlipAlign.left;

  final String text;
  final bool bold;

  /// Letra doble (la comanda se lee de lejos).
  final bool big;
  final SlipAlign align;

  bool get isRule => text.isEmpty && !bold && !big;
}

/// Caracteres por linea en fuente A: 32 en 58 mm y 48 en 80 mm.
int columnsFor(int widthMm, {bool big = false}) {
  final columns = widthMm >= 80 ? 48 : 32;
  return big ? columns ~/ 2 : columns;
}

/// Texto a la izquierda y valor a la derecha en el mismo renglon.
String spread(String left, String right, int columns) {
  final room = columns - right.length - 1;
  final cut = left.length > room
      ? left.substring(0, room < 0 ? 0 : room)
      : left;
  return '$cut${' ' * (columns - cut.length - right.length)}$right';
}

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _date(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';

String _header(OrderView order) => switch (order.kind) {
  OrderKind.table => 'MESA ${order.tableLabel}',
  OrderKind.delivery => 'DOMICILIO',
  _ => order.kind.label.toUpperCase(),
};

/// Comanda de una estacion: numero, tipo, mesa, hora, items, adicionales y
/// notas, en letra grande (RF-005-04).
List<SlipLine> kitchenSlip({
  required OrderView order,
  required List<OrderLine> lines,
  required String station,
  required int batch,
  required DateTime at,
  bool copy = false,
}) => [
  if (copy)
    const SlipLine('*** COPIA ***', bold: true, align: SlipAlign.center),
  SlipLine(station.toUpperCase(), bold: true, align: SlipAlign.center),
  SlipLine(_header(order), big: true, bold: true, align: SlipAlign.center),
  SlipLine(
    '${order.number}  tanda $batch  ${_hhmm(at)}',
    align: SlipAlign.center,
  ),
  const SlipLine.rule(),
  for (final line in lines) ...[
    SlipLine('${line.quantity} x ${line.name}', big: true, bold: true),
    for (final m in line.modifiers) SlipLine('  + ${m.name}', big: true),
    if (line.note != null) SlipLine('  > ${line.note}', big: true),
  ],
  const SlipLine.rule(),
];

/// Ticket del cliente (RF-005-05, RF-005-06). Los datos del cliente de un
/// domicilio solo van en la copia del domiciliario.
List<SlipLine> receiptSlip({
  required String merchantName,
  required String registerName,
  required OrderView order,
  required Map<PaymentMethod, int> payments,
  required int cashTendered,
  required DateTime at,
  required int widthMm,
  bool copy = false,
  bool forCourier = false,
  bool preBill = false,
}) {
  final columns = columnsFor(widthMm);
  final change = cashTendered - (payments[PaymentMethod.cash] ?? 0);
  return [
    if (copy)
      const SlipLine('*** COPIA ***', bold: true, align: SlipAlign.center),
    if (forCourier)
      const SlipLine('COPIA DOMICILIARIO', bold: true, align: SlipAlign.center),
    if (preBill)
      const SlipLine(
        'PRECUENTA',
        big: true,
        bold: true,
        align: SlipAlign.center,
      ),
    SlipLine(merchantName, big: true, bold: true, align: SlipAlign.center),
    SlipLine(registerName, align: SlipAlign.center),
    SlipLine(
      '${order.number}  ${_date(at)} ${_hhmm(at)}',
      align: SlipAlign.center,
    ),
    SlipLine(order.title, align: SlipAlign.center),
    const SlipLine.rule(),
    for (final line in order.lines) ...[
      SlipLine(
        spread(
          '${line.quantity} x ${line.name}',
          formatCop(line.total),
          columns,
        ),
      ),
      for (final m in line.modifiers)
        SlipLine(
          m.price > 0 ? '  + ${m.name} ${formatCop(m.price)}' : '  + ${m.name}',
        ),
    ],
    const SlipLine.rule(),
    SlipLine(spread('Subtotal', formatCop(order.subtotal), columns)),
    if (order.discount > 0)
      SlipLine(spread('Descuento', formatCop(-order.discount), columns)),
    if (order.deliveryFee > 0)
      SlipLine(spread('Domicilio', formatCop(order.deliveryFee), columns)),
    SlipLine(spread('TOTAL', formatCop(order.total), columns), bold: true),
    for (final method in PaymentMethod.values)
      if ((payments[method] ?? 0) > 0)
        SlipLine(
          spread(
            method == PaymentMethod.cash ? 'Efectivo recibido' : method.label,
            formatCop(
              method == PaymentMethod.cash ? cashTendered : payments[method]!,
            ),
            columns,
          ),
        ),
    if (change > 0) SlipLine(spread('Vueltas', formatCop(change), columns)),
    if (forCourier) ...[
      const SlipLine.rule(),
      SlipLine('Cliente: ${order.customerName}', bold: true),
      SlipLine('Tel: ${order.customerPhone}'),
      SlipLine('Dir: ${order.customerAddress}', bold: true),
    ],
    const SlipLine.rule(),
    const SlipLine(
      'Este documento no es una factura electronica.',
      align: SlipAlign.center,
    ),
    if (preBill)
      const SlipLine('Por favor pague en la caja.', align: SlipAlign.center)
    else
      const SlipLine('Gracias por su compra', align: SlipAlign.center),
  ];
}

/// Pagina de prueba (RF-005-03).
List<SlipLine> testSlip({
  required String printerName,
  required int widthMm,
}) => [
  const SlipLine('Cartica POS', big: true, bold: true, align: SlipAlign.center),
  const SlipLine('Pagina de prueba', align: SlipAlign.center),
  SlipLine(printerName, align: SlipAlign.center),
  SlipLine(
    'Ancho $widthMm mm, ${columnsFor(widthMm)} letras',
    align: SlipAlign.center,
  ),
  const SlipLine.rule(),
  SlipLine('1234567890' * (columnsFor(widthMm) ~/ 10)),
  const SlipLine('Tildes: a e i o u n - á é í ó ú ñ ¿ ¡'),
  const SlipLine('LETRA GRANDE', big: true),
];

/// Vista en texto plano, para la pantalla y para copiar.
String slipText(List<SlipLine> lines, int widthMm) {
  final columns = columnsFor(widthMm);
  final buffer = StringBuffer();
  for (final line in lines) {
    if (line.isRule) {
      buffer.writeln('-' * columns);
      continue;
    }
    final width = line.big ? columns ~/ 2 : columns;
    final text = line.text.length > width && !line.big
        ? line.text.substring(0, width)
        : line.text;
    if (line.align == SlipAlign.center && text.length < columns) {
      buffer.writeln('${' ' * ((columns - text.length) ~/ 2)}$text');
    } else {
      buffer.writeln(text);
    }
  }
  return buffer.toString();
}
