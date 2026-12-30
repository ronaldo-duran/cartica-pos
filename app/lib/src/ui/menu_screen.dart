import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/menu/menu_repository.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../features/shift/shift_repository.dart';
import '../money/cop.dart';
import 'theme/cartica_theme.dart';

final menuProvider = FutureProvider.autoDispose<List<MenuCategory>>(
  (ref) => ref.watch(menuRepositoryProvider).load(),
);

/// La carta de la caja con el interruptor de agotado (HU-002-04). Funciona
/// sin internet.
class MenuView extends ConsumerWidget {
  const MenuView({required this.staff, super.key});

  final Staff staff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canHandleCash(staff.role))
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text('Tu rol no abre ni cierra turnos.'),
          ),
        Expanded(child: _list(context, ref, menu)),
      ],
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<MenuCategory>> menu,
  ) {
    return switch (menu) {
      AsyncData(:final value) when value.isEmpty => const Center(
        child: Text(
          'Todavía no hay carta. Ármala en el panel; la caja la trae sola.',
          key: Key('menu-empty'),
        ),
      ),
      AsyncData(:final value) => CustomScrollView(
        slivers: [
          for (final category in value) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              sliver: SliverToBoxAdapter(
                child: Text(
                  category.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: CarticaColors.of(context).ink,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 420,
                  mainAxisExtent: 80,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: category.products.length,
                itemBuilder: (context, i) =>
                    _product(context, ref, category.products[i]),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
      AsyncError(:final error) => Center(child: Text('Error: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _product(BuildContext context, WidgetRef ref, MenuProduct product) {
    final c = CarticaColors.of(context);
    final soldOut = product.isSoldOut;
    return Material(
      color: soldOut ? c.brandTint : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: SwitchListTile(
          key: Key('sold-out-${product.id}'),
          title: Text(
            product.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            soldOut
                ? 'Agotado · ${formatCop(product.price)}'
                : formatCop(product.price),
            style: TextStyle(
              fontWeight: soldOut ? FontWeight.w600 : null,
              color: soldOut ? c.brandText : c.muted,
            ),
          ),
          value: !soldOut,
          onChanged: (available) async {
            await ref
                .read(menuRepositoryProvider)
                .setSoldOut(
                  productId: product.id,
                  soldOut: !available,
                  staffId: staff.id,
                );
            ref.invalidate(menuProvider);
          },
        ),
      ),
    );
  }
}
