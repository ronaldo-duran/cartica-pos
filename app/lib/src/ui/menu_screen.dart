import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/menu/menu_repository.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import 'sync_status_bar.dart';

final menuProvider = FutureProvider.autoDispose<List<MenuCategory>>(
  (ref) => ref.watch(menuRepositoryProvider).load(),
);

/// La carta de la caja con el interruptor de agotado (HU-002-04). Funciona
/// sin internet.
class MenuScreen extends ConsumerWidget {
  const MenuScreen({required this.staff, super.key});

  final Staff staff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider);
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      appBar: AppBar(title: const Text('Carta y agotados')),
      body: switch (menu) {
        AsyncData(:final value) when value.isEmpty => const Center(
          child: Text(
            'Todavia no hay carta. Armala en el panel; la caja la trae sola.',
            key: Key('menu-empty'),
          ),
        ),
        AsyncData(:final value) => ListView(
          children: [
            for (final category in value) ...[
              ListTile(
                title: Text(
                  category.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final product in category.products)
                SwitchListTile(
                  key: Key('sold-out-${product.id}'),
                  title: Text(product.name),
                  subtitle: Text(
                    product.isSoldOut
                        ? 'Agotado · ${formatCop(product.price)}'
                        : formatCop(product.price),
                  ),
                  value: !product.isSoldOut,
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
            ],
          ],
        ),
        AsyncError(:final error) => Center(child: Text('Error: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
