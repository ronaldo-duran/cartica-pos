import 'package:material_ui/material_ui.dart';

import '../features/menu/menu_repository.dart';
import '../features/orders/order_repository.dart';
import '../money/cop.dart';
import 'theme/cartica_theme.dart';

/// Cantidad, adicionales y nota que eligio quien toma el pedido.
class ItemChoice {
  const ItemChoice(this.quantity, this.optionIds, this.note);

  final int quantity;
  final List<String> optionIds;
  final String note;
}

/// Dialogo para agregar un producto con adicionales (RF-003-02). El boton
/// dice cuanto suma. Lo usan la caja y el celular del mesero.
class ItemDialog extends StatefulWidget {
  const ItemDialog({required this.product, super.key});

  final MenuProduct product;

  @override
  State<ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<ItemDialog> {
  var _quantity = 1;
  final _selected = <String>{};
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int get _total {
    var unit = widget.product.price;
    for (final g in widget.product.modifierGroups) {
      for (final o in g.options) {
        if (_selected.contains(o.id)) {
          unit += o.price;
        }
      }
    }
    return unit * _quantity;
  }

  void _accept() {
    final ids = [
      for (final g in widget.product.modifierGroups)
        for (final o in g.options)
          if (_selected.contains(o.id)) o.id,
    ];
    try {
      OrderRepository.validateModifiers(widget.product, ids);
    } on OrderException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    Navigator.of(context).pop(ItemChoice(_quantity, ids, _note.text));
  }

  static String _rule(MenuModifierGroup g) =>
      switch ((g.minChoices, g.maxChoices)) {
        (0, final max) => 'Hasta $max',
        (final min, final max) when min == max => 'Elige $min',
        (final min, final max) => 'Elige de $min a $max',
      };

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    TextStyle label(double size) =>
        TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: c.ink);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.product.name,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        Text(
                          formatCop(widget.product.price),
                          style: TextStyle(fontSize: 16, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('item-cancel'),
                    tooltip: 'Cancelar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Cantidad', style: label(16))),
                          _Step(
                            key: const Key('qty-minus'),
                            icon: Icons.remove,
                            label: 'Uno menos',
                            onPressed: _quantity > 1
                                ? () => setState(() => _quantity--)
                                : null,
                          ),
                          SizedBox(
                            width: 56,
                            child: Text(
                              '$_quantity',
                              key: const Key('qty'),
                              textAlign: TextAlign.center,
                              style: label(22),
                            ),
                          ),
                          _Step(
                            key: const Key('qty-plus'),
                            icon: Icons.add,
                            label: 'Uno más',
                            onPressed: _quantity < 99
                                ? () => setState(() => _quantity++)
                                : null,
                          ),
                        ],
                      ),
                      for (final group in widget.product.modifierGroups) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: Text(group.name, style: label(16))),
                            Text(
                              _rule(group),
                              style: TextStyle(fontSize: 14, color: c.muted),
                            ),
                          ],
                        ),
                        for (final option in group.options)
                          _Option(
                            key: Key('option-${option.id}'),
                            option: option,
                            selected: _selected.contains(option.id),
                            onTap: () => setState(() {
                              _error = null;
                              if (!_selected.remove(option.id)) {
                                _selected.add(option.id);
                              }
                            }),
                          ),
                      ],
                      const SizedBox(height: 16),
                      Text('Nota para la cocina', style: label(16)),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('item-note'),
                        controller: _note,
                        maxLength: 80,
                        decoration: InputDecoration(
                          hintText: 'Por ejemplo, sin sal',
                          hintStyle: TextStyle(color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _error!,
                    key: const Key('item-error'),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: c.brandText,
                    ),
                  ),
                ),
              FilledButton(
                key: const Key('item-add'),
                style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
                onPressed: _accept,
                child: Text(
                  'Agregar por ${formatCop(_total)}',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return IconButton(
      tooltip: label,
      icon: Icon(icon),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(56, 52),
        backgroundColor: c.brandTint,
        foregroundColor: c.brandText,
        disabledBackgroundColor: c.sunken,
        disabledForegroundColor: c.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.option,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final MenuOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        checked: selected,
        child: Material(
          color: selected ? c.brandTint : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: selected ? c.brand : c.line,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      color: selected ? c.brand : c.muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        option.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Text(
                      option.price > 0
                          ? '+${formatCop(option.price)}'
                          : 'Sin costo',
                      style: TextStyle(fontSize: 15, color: c.muted),
                    ),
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
