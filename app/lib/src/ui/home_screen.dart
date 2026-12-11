import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/session/local_store.dart';
import '../features/session/session_controller.dart';
import 'menu_screen.dart';
import 'printers_screen.dart';
import 'shift_screens.dart';
import 'sync_status_bar.dart';
import 'update_banner.dart';

/// Inicio de la caja con una persona adentro. La venta llega con la spec 003.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({required this.staff, required this.info, super.key});

  final Staff staff;
  final RegisterInfo info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${info.merchantName} · ${info.registerName}'),
        actions: [
          if (staff.role == 'owner')
            IconButton(
              key: const Key('open-printers'),
              tooltip: 'Impresoras',
              icon: const Icon(Icons.print),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PrintersScreen()),
              ),
            ),
          IconButton(
            key: const Key('sign-out'),
            tooltip: 'Salir',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      body: Column(
        children: [
          const UpdateBanner(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hola, ${staff.name}. La caja esta lista.',
                      key: const Key('welcome'),
                    ),
                    const SizedBox(height: 16),
                    ShiftPanel(staff: staff),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      key: const Key('open-menu'),
                      icon: const Icon(Icons.restaurant_menu),
                      label: const Text('Carta y agotados'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MenuScreen(staff: staff),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
