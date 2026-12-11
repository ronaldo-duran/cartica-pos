import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/session/providers.dart';
import '../features/sync/sync_status.dart';
import '../features/updates/update_service.dart';
import 'shift_screens.dart';

final updateStatusProvider = FutureProvider.autoDispose<UpdateStatus>((ref) {
  // Se vuelve a leer cada vez que cambia la sincronizacion.
  ref.watch(syncStatusProvider);
  return ref.watch(updateServiceProvider).status();
});

/// La version de la caja ya no sirve: no se abren pedidos nuevos, pero lo
/// pendiente se conserva (CA-009-02).
final mustUpdateProvider = Provider.autoDispose<bool>((ref) {
  final outdated = ref.watch(syncStatusProvider).outdated;
  final status = ref.watch(updateStatusProvider).value;
  return outdated || (status?.mandatory ?? false);
});

/// Aviso de version nueva con el boton para actualizar (RF-009-04,
/// RF-009-06).
class UpdateBanner extends ConsumerStatefulWidget {
  const UpdateBanner({super.key});

  @override
  ConsumerState<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends ConsumerState<UpdateBanner> {
  double? _progress;
  String? _error;

  Future<void> _update(UpdateStatus status) async {
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      await ref
          .read(updateServiceProvider)
          .downloadAndInstall(
            status.latest!,
            onProgress: (p) {
              if (mounted) {
                setState(() => _progress = p);
              }
            },
          );
      if (mounted) {
        setState(() => _progress = null);
      }
    } on Exception catch (e) {
      if (mounted) {
        setState(() {
          _progress = null;
          _error = e is UpdateCorrupt
              ? e.toString()
              : 'No se pudo descargar la actualizacion. Revisa el internet.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(updateStatusProvider).value;
    final mustUpdate = ref.watch(mustUpdateProvider);
    final shiftOpen = ref.watch(currentShiftProvider).value != null;
    if (status == null || (!status.available && !mustUpdate)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final latest = status.latest;
    final canUpdate =
        latest != null &&
        status.available &&
        _progress == null &&
        (mustUpdate || !shiftOpen);
    return MaterialBanner(
      key: const Key('update-banner'),
      backgroundColor: mustUpdate
          ? scheme.errorContainer
          : scheme.secondaryContainer,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mustUpdate
                ? 'Esta version (${status.current}) ya no es compatible. '
                      'Actualiza para seguir vendiendo; lo pendiente no se '
                      'pierde.'
                : 'Hay una version nueva: ${latest!.version}.',
            key: const Key('update-text'),
          ),
          if (latest?.notes != null && status.available) Text(latest!.notes!),
          if (!mustUpdate && shiftOpen)
            const Text(
              'Cierra el turno para actualizar.',
              key: Key('update-after-shift'),
            ),
          if (_progress != null)
            LinearProgressIndicator(value: _progress == 0 ? null : _progress),
          if (_error != null)
            Text(
              _error!,
              key: const Key('update-error'),
              style: TextStyle(color: scheme.error),
            ),
        ],
      ),
      actions: [
        FilledButton(
          key: const Key('update-now'),
          onPressed: canUpdate ? () => _update(status) : null,
          child: const Text('Actualizar'),
        ),
      ],
    );
  }
}
