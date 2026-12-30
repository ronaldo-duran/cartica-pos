import 'package:material_ui/material_ui.dart';

import '../../features/menu/menu_repository.dart';
import '../../money/cop.dart';
import '../theme/cartica_theme.dart';
import 'pill_button.dart';

/// Minusculas y sin tildes: "Patacón" y "patacon" son lo mismo (RF-018-05).
String foldText(String text) {
  const from = 'áéíóúüàèìòùâêîôûñ';
  const to = 'aeiouuaeiouaeioun';
  final out = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final i = from.indexOf(char);
    out.write(i < 0 ? char : to[i]);
  }
  return out.toString();
}

/// Productos de la categoria [categoryId] (o todos) cuyo nombre contiene
/// [query]. Al buscar se mira toda la carta.
List<MenuProduct> filterProducts(
  List<MenuCategory> menu, {
  String? categoryId,
  String query = '',
}) {
  final q = foldText(query.trim());
  return [
    for (final c in menu)
      if (q.isNotEmpty || categoryId == null || c.id == categoryId)
        for (final p in c.products)
          if (foldText(p.name).contains(q)) p,
  ];
}

/// Carta para tomar el pedido: categorias, busqueda y productos en botones
/// grandes. La usan la caja y el celular del mesero (RF-018-13).
class ProductPicker extends StatefulWidget {
  const ProductPicker({
    required this.menu,
    required this.units,
    required this.onAdd,
    this.keyPrefix = 'add-',
    this.enabled = true,
    super.key,
  });

  final List<MenuCategory> menu;

  /// Unidades que ya lleva el pedido, por producto.
  final Map<String, int> units;
  final void Function(MenuProduct product) onAdd;
  final String keyPrefix;
  final bool enabled;

  @override
  State<ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<ProductPicker> {
  final _query = TextEditingController();
  String? _category;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final products = filterProducts(
      widget.menu,
      categoryId: _category,
      query: _query.text,
    );
    final search = TextField(
      key: const Key('product-search'),
      controller: _query,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Buscar producto',
        hintStyle: TextStyle(color: c.muted),
        prefixIcon: const Icon(Icons.search),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        suffixIcon: _query.text.isEmpty
            ? null
            : IconButton(
                key: const Key('product-search-clear'),
                tooltip: 'Borrar la búsqueda',
                icon: const Icon(Icons.backspace_outlined),
                onPressed: () => setState(_query.clear),
              ),
      ),
    );
    final pills = [
      PillButton(
        key: const Key('category-all'),
        label: 'Todo',
        selected: _category == null,
        onPressed: () => setState(() => _category = null),
      ),
      for (final category in widget.menu)
        PillButton(
          key: Key('category-${category.id}'),
          label: category.name,
          selected: _category == category.id,
          onPressed: () => setState(() => _category = category.id),
        ),
    ];
    return LayoutBuilder(
      builder: (context, size) {
        final roomy = size.maxWidth >= 520;
        final side = roomy ? 20.0 : 12.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(side, 12, side, 12),
              child: roomy
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: pills,
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(width: 220, child: search),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        search,
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(spacing: 8, children: pills),
                        ),
                      ],
                    ),
            ),
            Expanded(
              child: products.isEmpty
                  ? Center(
                      child: Text(
                        widget.menu.isEmpty
                            ? 'Todavía no hay carta. Ármala en el panel.'
                            : 'No hay productos con ese nombre.',
                        key: const Key('products-empty'),
                        style: TextStyle(fontSize: 16, color: c.muted),
                      ),
                    )
                  : GridView.builder(
                      key: const Key('order-menu'),
                      padding: EdgeInsets.fromLTRB(side, 0, side, 16),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisExtent: 96,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                          ),
                      itemCount: products.length,
                      itemBuilder: (context, i) {
                        final p = products[i];
                        return ProductTile(
                          key: Key('${widget.keyPrefix}${p.id}'),
                          product: p,
                          units: widget.units[p.id] ?? 0,
                          onTap: p.isSoldOut || !widget.enabled
                              ? null
                              : () => widget.onAdd(p),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Un producto: nombre, precio y cuantas unidades lleva el pedido.
class ProductTile extends StatelessWidget {
  const ProductTile({
    required this.product,
    required this.units,
    required this.onTap,
    super.key,
  });

  final MenuProduct product;
  final int units;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final soldOut = product.isSoldOut;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: soldOut ? c.sunken : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: units > 0
              ? BorderSide(color: c.brand, width: 2)
              : BorderSide(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: soldOut ? c.muted : c.ink,
                          ),
                        ),
                      ),
                      if (units > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: UnitsBadge(units, solid: true),
                        ),
                    ],
                  ),
                ),
                Text(
                  soldOut ? 'Agotado' : formatCop(product.price),
                  maxLines: 1,
                  style: TextStyle(fontSize: 15, color: c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cantidad en un cuadrito: gris si ya esta en cocina, rojo si falta enviar.
class UnitsBadge extends StatelessWidget {
  const UnitsBadge(
    this.units, {
    this.solid = false,
    this.sent = false,
    super.key,
  });

  final int units;
  final bool solid;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final (back, text) = solid
        ? (c.brand, c.surface)
        : sent
        ? (c.sunken, c.ink)
        : (c.brandTint, c.brandText);
    return Container(
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          '$units',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: text,
          ),
        ),
      ),
    );
  }
}
