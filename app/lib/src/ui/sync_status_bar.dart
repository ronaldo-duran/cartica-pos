import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/sync/sync_status.dart';

/// En linea o sin conexion, pendientes y ultima sincronizacion, siempre a la
/// vista (RF-004-07). Avisa si la caja lleva mas de un dia sin sincronizar
/// (RF-004-08) o si hay que actualizar la app (RF-004-09).
class SyncStatusBar extends ConsumerWidget {
  const SyncStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final scheme = Theme.of(context).colorScheme;

    final (icon, label, color) = switch (status) {
      SyncStatus(outdated: true) => (
        Icons.system_update,
        'Actualiza la app para sincronizar',
        scheme.error,
      ),
      SyncStatus(stale: true) => (
        Icons.warning_amber,
        'Mas de un dia sin sincronizar. Revisa el internet.',
        scheme.error,
      ),
      SyncStatus(online: true) => (
        Icons.cloud_done,
        'En linea',
        scheme.primary,
      ),
      SyncStatus(outcome: null) => (
        Icons.cloud_sync,
        'Conectando...',
        scheme.outline,
      ),
      _ => (Icons.cloud_off, 'Sin conexion', scheme.outline),
    };

    final parts = <String>[
      label,
      '${status.pending} por subir',
      if (status.quarantined > 0) '${status.quarantined} rechazados',
      if (status.lastSyncAt != null)
        'Ultima: ${_time(status.lastSyncAt!.toLocal())}',
    ];

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('sync-status'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        color: color.withValues(alpha: 0.12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                parts.join(' · '),
                key: const Key('sync-status-text'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _time(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')} '
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
