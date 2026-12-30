import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/floor_models.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import 'theme/cartica_theme.dart';
import 'widgets/order_tile.dart';
import 'widgets/pill_button.dart';

/// El plano que bajo con la carta (RF-017-04).
final floorProvider = FutureProvider.autoDispose<List<FloorArea>>(
  (ref) => ref.watch(menuRepositoryProvider).floor(),
);

/// Plano de un comercio con el estado de cada mesa (RF-017-05). Escala la
/// cuadricula al espacio disponible sin perder la proporcion (RNF-017-01).
/// Con [grid] muestra las mesas como botones, para pantallas angostas
/// (RF-018-04).
class FloorPlanView extends StatefulWidget {
  const FloorPlanView({
    required this.areas,
    required this.orders,
    required this.now,
    required this.onTable,
    this.grid = false,
    super.key,
  });

  final List<FloorArea> areas;

  /// Pedidos abiertos de la caja; los de mesa se cruzan por nombre.
  final List<OrderView> orders;
  final DateTime now;
  final bool grid;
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
    final area = areas[index];
    final chips = areas.length > 1
        ? Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, a) in areas.indexed)
                  PillButton(
                    key: Key('floor-area-$i'),
                    label: a.name,
                    selected: i == index,
                    onPressed: () => setState(() => _area = i),
                  ),
              ],
            ),
          )
        : null;
    if (widget.grid) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?chips,
          _AreaGrid(
            area: area,
            byTable: byTable,
            now: widget.now,
            onTable: widget.onTable,
          ),
        ],
      );
    }
    final canvas = _AreaCanvas(
      area: area,
      byTable: byTable,
      now: widget.now,
      onTable: widget.onTable,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = constraints.hasBoundedHeight;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
          children: [
            ?chips,
            if (bounded) Expanded(child: canvas) else canvas,
            const Padding(padding: EdgeInsets.only(top: 12), child: _Legend()),
          ],
        );
      },
    );
  }
}

/// Que significa cada color, con su nombre (RNF-018-02).
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    Widget item(String label, Color color, Color border) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border, width: 1.5),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 14, color: c.ink)),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 22,
      runSpacing: 6,
      children: [
        item('Libre', c.surface, c.freeBorder),
        item('Ocupada', c.brand, c.brand),
        item('Pidió la cuenta', c.bill, c.bill),
      ],
    );
  }
}

class _AreaGrid extends StatelessWidget {
  const _AreaGrid({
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
  Widget build(BuildContext context) => GridView(
    key: const Key('floor-grid'),
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 150,
      mainAxisExtent: 104,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
    ),
    children: [
      for (final t in area.tables)
        _TableBox(
          table: t,
          order: byTable[t.name.toLowerCase()],
          now: now,
          round: false,
          onTap: () => onTable(t, byTable[t.name.toLowerCase()]),
        ),
    ],
  );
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
    return LayoutBuilder(
      builder: (context, constraints) {
        // La celda nunca pasa de 64 px para que en pantallas grandes el
        // plano no se vuelva gigante.
        final byWidth = constraints.maxWidth / area.width;
        final byHeight = constraints.maxHeight / area.height;
        final cell = min(min(byWidth, byHeight), 64.0);
        Rect rect(FloorItem i) => Rect.fromLTWH(
          i.x * cell,
          i.y * cell,
          i.width * cell,
          i.height * cell,
        );
        return Center(
          heightFactor: constraints.hasBoundedHeight ? null : 1,
          child: SizedBox(
            key: const Key('floor-canvas'),
            width: area.width * cell,
            height: area.height * cell,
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
                      round: t.shape == 'round',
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
  'restroom': 'Baño',
  'plant': 'Planta',
};

class _ElementBox extends StatelessWidget {
  const _ElementBox({required this.element});

  final FloorElement element;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final wall = element.kind == 'wall';
    final label = element.label ?? _elementLabels[element.kind] ?? '';
    return Container(
      decoration: BoxDecoration(
        color: wall ? c.freeBorder : c.planElement,
        borderRadius: BorderRadius.circular(wall ? 2 : 10),
      ),
      alignment: Alignment.center,
      child: label.isEmpty
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Text(
                  label,
                  style: TextStyle(fontSize: 14, color: c.muted),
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
    required this.round,
    required this.onTap,
  });

  final FloorTable table;
  final OrderView? order;
  final DateTime now;
  final bool round;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final busy = order != null;
    final bill = order?.billRequested ?? false;
    final (background, foreground, side) = bill
        ? (c.bill, c.billInk, BorderSide.none)
        : busy
        ? (c.brand, c.surface, BorderSide.none)
        : (c.surface, c.ink, BorderSide(color: c.freeBorder, width: 2));
    final time = busy ? elapsedLabel(order!.createdAt, now) : '';
    TextStyle style(double size, FontWeight weight) => TextStyle(
      fontSize: size,
      height: 1.25,
      fontWeight: weight,
      color: foreground,
    );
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
        shape: round
            ? StadiumBorder(side: side)
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: side,
              ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: round ? 12 : 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(table.name, style: style(22, FontWeight.w700)),
                    if (!busy)
                      Text('Libre', style: style(13, FontWeight.w500))
                    else ...[
                      Text(
                        formatCop(order!.total),
                        style: style(15, FontWeight.w700),
                      ),
                      Text(
                        bill ? 'Cuenta $time' : time,
                        style: style(13, FontWeight.w500),
                      ),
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
