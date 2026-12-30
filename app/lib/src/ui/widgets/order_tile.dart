import 'package:material_ui/material_ui.dart';

import '../../features/orders/order_repository.dart';
import '../../money/cop.dart';
import '../theme/cartica_theme.dart';

/// Pesos en una sola linea y con cifras del mismo ancho.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    this.size = 16,
    this.color,
    this.weight = FontWeight.w700,
    super.key,
  });

  final int amount;
  final double size;
  final Color? color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Text(
    formatCop(amount),
    maxLines: 1,
    softWrap: false,
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color ?? CarticaColors.of(context).ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

/// Tiempo abierto, corto: `52 min`, `1 h 10`.
String elapsedLabel(DateTime from, DateTime now) {
  final minutes = now.difference(from).inMinutes;
  if (minutes < 60) {
    return '${minutes < 0 ? 0 : minutes} min';
  }
  return '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
}

/// Primero los que pidieron la cuenta y despues del mas antiguo al mas nuevo
/// (RF-018-03).
List<OrderView> sortOpenOrders(List<OrderView> orders) =>
    [...orders]..sort((a, b) {
      if (a.billRequested != b.billRequested) {
        return a.billRequested ? -1 : 1;
      }
      final byTime = a.createdAt.compareTo(b.createdAt);
      return byTime != 0 ? byTime : a.number.compareTo(b.number);
    });

/// Un pedido abierto en una lista: que es, cuanto lleva y su total.
class OrderTile extends StatelessWidget {
  const OrderTile({
    required this.order,
    required this.now,
    required this.onTap,
    super.key,
  });

  final OrderView order;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final bill = order.billRequested;
    final ink = bill ? c.warnInk : c.ink;
    final time = elapsedLabel(order.createdAt, now);
    return Semantics(
      button: true,
      child: Material(
        color: bill ? c.warnTint : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: bill ? c.warnTint : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                        Text(
                          bill ? 'Pidió la cuenta, $time' : time,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: bill ? c.warnInk : c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  MoneyText(order.total, color: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
