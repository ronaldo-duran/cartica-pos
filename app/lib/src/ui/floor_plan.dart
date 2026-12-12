import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/floor_models.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';

/// El plano que bajo con la carta (RF-017-04).
final floorProvider = FutureProvider.autoDispose<List<FloorArea>>(
  (ref) => ref.watch(menuRepositoryProvider).floor(),
);

/// Plano de un comercio con el estado de cada mesa (RF-017-05). Escala la
/// cuadricula al ancho disponible sin perder la proporcion (RNF-017-01).
class FloorPlanView extends StatefulWidget {
  const FloorPlanView({
    required this.areas,
    required this.orders,
    required this.now,
    required this.onTable,
    super.key,
  });

  final List<FloorArea> areas;

  /// Pedidos abiertos de la caja; los de mesa se cruzan por nombre.
  final List<OrderView> orders;
  final DateTime now;
  final void Function(FloorTable table, OrderView? order) onTable;

  @override
  State<FloorPlanView> createState() => _FloorPlanViewState();
}

class _FloorPlanViewState extends State<FloorPlanView> {
  var _area = 0;

  @override
  Widget build(BuildContext context) {
    final areas = widget.areas;
    final index = _area < areas.length ? _area : 0;
    final byTable = {
      for (final o in widget.orders)
        if (o.kind == OrderKind.table && o.tableLabel != null)
          o.tableLabel!.toLowerCase(): o,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (areas.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (i, a) in areas.indexed)
                  ChoiceChip(
                    key: Key('floor-area-$i'),
                    label: Text(a.name),
                    selected: i == index,
                    onSelected: (_) => setState(() => _area = i),
                  ),
              ],
            ),
          ),
        _AreaCanvas(
          area: areas[index],
          byTable: byTable,
          now: widget.now,
          onTable: widget.onTable,
        ),
      ],
    );
  }
}

class _AreaCanvas extends StatelessWidget {
  const _AreaCanvas({
    required this.area,
    required this.byTable,
    required this.now,
    required this.onTable,
  });

  final FloorArea area;
  final Map<String, OrderView> byTable;
  final DateTime now;
  final void Function(FloorTable table, OrderView? order) onTable;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // La celda nunca pasa de 56 px para que en pantallas grandes el
        // plano no se vuelva gigante.
        final cell = (constraints.maxWidth / area.width).clamp(8.0, 56.0);
        Rect rect(FloorItem i) => Rect.fromLTWH(
          i.x * cell,
          i.y * cell,
          i.width * cell,
          i.height * cell,
        );
        return Center(
          child: Container(
            key: const Key('floor-canvas'),
            width: area.width * cell,
            height: area.height * cell,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Stack(
              children: [
                for (final e in area.elements)
                  Positioned.fromRect(
                    rect: rect(e),
                    child: _ElementBox(element: e),
                  ),
                for (final t in area.tables)
                  Positioned.fromRect(
                    rect: rect(t).deflate(2),
                    child: _TableBox(
                      table: t,
                      order: byTable[t.name.toLowerCase()],
                      now: now,
                      onTap: () => onTable(t, byTable[t.name.toLowerCase()]),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

const _elementLabels = {
  'wall': '',
  'bar': 'Barra',
  'door': 'Puerta',
  'kitchen': 'Cocina',
  'restroom': 'Bano',
  'plant': 'Planta',
};

class _ElementBox extends StatelessWidget {
  const _ElementBox({required this.element});

  final FloorElement element;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wall = element.kind == 'wall';
    final label = element.label ?? _elementLabels[element.kind] ?? '';
    return Container(
      color: wall ? scheme.outline : scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: label.isEmpty
          ? null
          : FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Text(
                  label,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
    );
  }
}

class _TableBox extends StatelessWidget {
  const _TableBox({
    required this.table,
    required this.order,
    required this.now,
    required this.onTap,
  });

  final FloorTable table;
  final OrderView? order;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = order != null;
    final bill = order?.billRequested ?? false;
    final minutes = busy ? now.difference(order!.createdAt).inMinutes : 0;
    final background = bill
        ? scheme.tertiary
        : busy
        ? scheme.primary
        : scheme.surface;
    final foreground = bill
        ? scheme.onTertiary
        : busy
        ? scheme.onPrimary
        : scheme.onSurface;
    final shape = table.shape == 'round'
        ? const StadiumBorder()
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
    return Semantics(
      button: true,
      label: bill
          ? 'Mesa ${table.name}, cuenta pedida, ${formatCop(order!.total)}'
          : busy
          ? 'Mesa ${table.name}, ocupada, ${formatCop(order!.total)}'
          : 'Mesa ${table.name}, libre',
      child: Material(
        key: Key('floor-table-${table.name}'),
        color: background,
        shape: shape.copyWith(side: BorderSide(color: scheme.outline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      table.name,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (busy) ...[
                      Text(
                        formatCop(order!.total),
                        style: TextStyle(color: foreground),
                      ),
                      Text('$minutes min', style: TextStyle(color: foreground)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
