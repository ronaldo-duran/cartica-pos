import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/floor_models.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import 'floor_plan.dart';
import 'order_screens.dart';
import 'theme/cartica_theme.dart';
import 'update_banner.dart';
import 'widgets/order_tile.dart';

/// Mesas y pedidos abiertos: la primera pantalla con un turno abierto
/// (RF-018-03, RF-018-04).
class TablesView extends ConsumerWidget {
  const TablesView({required this.staff, super.key});

  final Staff staff;

  /// Tocar una mesa: la libre se abre, la ocupada se sigue (RF-017-05).
  Future<void> _onTable(
    BuildContext context,
    WidgetRef ref,
    FloorTable table,
    OrderView? order,
  ) async {
    if (order != null) {
      return openOrder(context, staff, order.id);
    }
    final messenger = ScaffoldMessenger.of(context);
    if (ref.read(mustUpdateProvider)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Actualiza la app para abrir pedidos nuevos.'),
        ),
      );
      return;
    }
    try {
      final created = await ref
          .read(orderRepositoryProvider)
          .create(staff: staff, kind: OrderKind.table, tableLabel: table.name);
      if (context.mounted) {
        await openOrder(context, staff, created.id);
      }
    } on OrderException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final floor = ref.watch(floorProvider).value;
    final orders = ref.watch(openOrdersProvider).value;
    if (floor == null || orders == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final sorted = sortOpenOrders(orders);
    final now = ref.watch(clockProvider)();
    final c = CarticaColors.of(context);
    return LayoutBuilder(
      builder: (context, size) {
        if (size.maxWidth >= wideBreakpoint) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (floor.isNotEmpty)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: FloorPlanView(
                      areas: floor,
                      orders: orders,
                      now: now,
                      onTable: (t, o) => _onTable(context, ref, t, o),
                    ),
                  ),
                ),
              if (floor.isEmpty)
                Expanded(child: _panel(context, sorted, now))
              else
                Container(
                  width: size.maxWidth >= 1000 ? 330 : 280,
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(left: BorderSide(color: c.line)),
                  ),
                  child: _panel(context, sorted, now),
                ),
            ],
          );
        }
        if (floor.isEmpty) {
          return _panel(context, sorted, now);
        }
        // Angosto: las mesas ya dicen su total; la lista solo trae lo que no
        // esta en el plano.
        final names = {
          for (final a in floor)
            for (final t in a.tables) t.name.toLowerCase(),
        };
        final others = [
          for (final o in sorted)
            if (o.kind != OrderKind.table ||
                !names.contains(o.tableLabel?.toLowerCase()))
              o,
        ];
        return _WithNewOrder(
          staff: staff,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FloorPlanView(
                areas: floor,
                orders: orders,
                now: now,
                grid: true,
                onTable: (t, o) => _onTable(context, ref, t, o),
              ),
              const SizedBox(height: 20),
              if (sorted.isEmpty)
                const Text('No hay pedidos abiertos.')
              else if (others.isNotEmpty) ...[
                Text(
                  'Fuera del plano',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 8),
                for (final o in others) _tile(context, o, now),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _tile(BuildContext context, OrderView o, DateTime now) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: OrderTile(
      key: Key('open-order-${o.number}'),
      order: o,
      now: now,
      onTap: () => openOrder(context, staff, o.id),
    ),
  );

  Widget _panel(BuildContext context, List<OrderView> orders, DateTime now) =>
      _WithNewOrder(
        staff: staff,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            _OpenOrdersHeader(orders: orders),
            const SizedBox(height: 10),
            for (final o in orders) _tile(context, o, now),
          ],
        ),
      );
}

/// Todos los pedidos abiertos en tarjetas, con o sin mesa.
class OpenOrdersView extends ConsumerWidget {
  const OpenOrdersView({required this.staff, super.key});

  final Staff staff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(openOrdersProvider).value;
    if (orders == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final now = ref.watch(clockProvider)();
    return _WithNewOrder(
      staff: staff,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            sliver: SliverToBoxAdapter(
              child: _OpenOrdersHeader(orders: orders),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 420,
                mainAxisExtent: 72,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              delegate: SliverChildListDelegate([
                for (final o in sortOpenOrders(orders))
                  OrderTile(
                    key: Key('open-order-${o.number}'),
                    order: o,
                    now: now,
                    onTap: () => openOrder(context, staff, o.id),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenOrdersHeader extends StatelessWidget {
  const _OpenOrdersHeader({required this.orders});

  final List<OrderView> orders;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final count = orders.length;
    return Row(
      children: [
        Expanded(
          child: Text(
            switch (count) {
              0 => 'No hay pedidos abiertos.',
              1 => '1 pedido abierto',
              _ => '$count pedidos abiertos',
            },
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
        ),
        if (count > 0)
          MoneyText(
            orders.fold(0, (sum, o) => sum + o.total),
            weight: FontWeight.w400,
            color: c.muted,
          ),
      ],
    );
  }
}

/// Deja el boton de nuevo pedido siempre a la mano, abajo.
class _WithNewOrder extends ConsumerWidget {
  const _WithNewOrder({required this.staff, required this.child});

  final Staff staff;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mustUpdate = ref.watch(mustUpdateProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: 520,
              child: FilledButton.icon(
                key: const Key('new-order'),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo pedido'),
                style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
                onPressed: mustUpdate
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NewOrderScreen(staff: staff),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
