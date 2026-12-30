import 'package:material_ui/material_ui.dart';

import '../../features/orders/order_repository.dart';
import '../theme/cartica_theme.dart';
import 'order_tile.dart';
import 'product_picker.dart';

/// Unidades por producto, para marcarlas en la carta.
Map<String, int> unitsByProduct(OrderView? order) {
  final units = <String, int>{};
  for (final l in order?.lines ?? const <OrderLine>[]) {
    units[l.productId] = (units[l.productId] ?? 0) + l.quantity;
  }
  return units;
}

/// Unidades que faltan por enviar a cocina (RF-018-06).
int unsentUnits(OrderView order) =>
    order.lines.where((l) => !l.sent).fold(0, (sum, l) => sum + l.quantity);

/// `Enviar 4 a cocina`, o que ya no falta nada.
String sendLabel(int unsent) =>
    unsent == 0 ? 'Todo enviado' : 'Enviar $unsent a cocina';

/// Lo que lleva el pedido, separado entre lo que falta por enviar y lo que
/// ya esta en cocina (RF-018-06).
class OrderLines extends StatelessWidget {
  const OrderLines({
    required this.order,
    required this.onRemove,
    this.canRemoveSent = true,
    this.keyPrefix = '',
    super.key,
  });

  final OrderView order;
  final void Function(OrderLine line)? onRemove;
  final bool canRemoveSent;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final unsent = [
      for (final l in order.lines)
        if (!l.sent) l,
    ];
    final sent = [
      for (final l in order.lines)
        if (l.sent) l,
    ];
    if (order.lines.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Toca un producto para agregarlo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: c.muted),
          ),
        ),
      );
    }
    Widget header(String text, Color color) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
    return ListView(
      key: Key('${keyPrefix}order-lines'),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      children: [
        if (unsent.isNotEmpty) ...[
          header('Sin enviar', c.brandText),
          for (final l in unsent) _line(context, l),
        ],
        if (sent.isNotEmpty) ...[
          header('En cocina', c.muted),
          for (final l in sent) _line(context, l),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _line(BuildContext context, OrderLine line) {
    final c = CarticaColors.of(context);
    final detail = [
      ...line.modifiers.map((m) => m.name),
      if (line.note != null) line.note!,
    ].join(' · ');
    final remove = onRemove;
    return Container(
      key: Key('${keyPrefix}line-${line.id}'),
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          UnitsBadge(line.quantity, sent: line.sent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(detail, style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MoneyText(line.total),
          if (!line.sent || canRemoveSent)
            IconButton(
              key: Key('${keyPrefix}remove-${line.id}'),
              tooltip: line.sent ? 'Anular' : 'Quitar',
              icon: Icon(Icons.close, color: c.muted),
              onPressed: remove == null ? null : () => remove(line),
            )
          else
            const SizedBox(width: 12),
        ],
      ),
    );
  }
}
