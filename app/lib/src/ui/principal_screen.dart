import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/lan/principal_controller.dart';
import '../features/session/local_store.dart';
import 'theme/cartica_theme.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/form_body.dart';

String _hhmm(DateTime t) {
  final local = t.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

/// Caja principal del local: recibe a los celulares de los meseros por el
/// wifi (spec 011). Solo el dueno la configura.
class PrincipalScreen extends ConsumerStatefulWidget {
  const PrincipalScreen({required this.staff, super.key});

  final Staff staff;

  @override
  ConsumerState<PrincipalScreen> createState() => _PrincipalScreenState();
}

class _PrincipalScreenState extends ConsumerState<PrincipalScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Equipos conectados y vencimiento del codigo, al dia.
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(ref.read(principalProvider.notifier).refresh()),
    );
    unawaited(Future.microtask(ref.read(principalProvider.notifier).refresh));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(principalProvider);
    final controller = ref.read(principalProvider.notifier);
    final port = controller.port;
    final c = CarticaColors.of(context);
    final heading = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: c.ink,
    );
    return CarticaScaffold(
      title: 'Caja principal',
      child: FormBody(
        children: [
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SwitchListTile(
              key: const Key('principal-switch'),
              title: const Text('Recibir pedidos de los meseros'),
              subtitle: const Text(
                'Los celulares le hablan a esta caja por el wifi del local, '
                'aunque no haya internet. Deja la app abierta.',
              ),
              value: state.running,
              onChanged: (on) => on ? controller.start() : controller.stop(),
            ),
          ),
          if (state.error != null)
            ErrorText(state.error!, key: const Key('principal-error')),
          if (state.running)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Text(
                    state.addresses.isEmpty
                        ? 'Sin red local: conecta la caja al wifi.'
                        : 'Dirección: ${state.addresses.map((a) => port == null || port == 8787 ? a : '$a:$port').join(' o ')}',
                    key: const Key('principal-address'),
                    style: heading,
                  ),
                  Text(
                    'Celulares conectados ahora: ${state.connected}',
                    key: const Key('principal-connected'),
                    style: TextStyle(fontSize: 15, color: c.muted),
                  ),
                  if (state.code case final code?) ...[
                    Text(
                      code.code,
                      key: const Key('principal-code'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 6,
                        color: c.brandText,
                      ),
                    ),
                    Text(
                      'Vence a las ${_hhmm(code.expiresAt)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: c.muted),
                    ),
                  ] else
                    FilledButton.icon(
                      key: const Key('principal-pair'),
                      icon: const Icon(Icons.phone_android),
                      label: const Text('Emparejar un celular'),
                      onPressed: () => controller.newCode(widget.staff.id),
                    ),
                ],
              ),
            ),
          if (state.failures.isNotEmpty)
            Panel(
              key: const Key('principal-failures'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ErrorText(
                    'No salió en: '
                    '${state.failures.map((f) => f.printer).toSet().join(', ')}',
                  ),
                  Wrap(
                    children: [
                      TextButton(
                        key: const Key('principal-retry'),
                        onPressed: controller.retry,
                        child: const Text('Reimprimir'),
                      ),
                      TextButton(
                        onPressed: controller.dismissFailures,
                        child: const Text('Descartar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Text('Celulares emparejados', style: heading),
          if (state.devices.isEmpty)
            Text(
              'Ninguno todavía.',
              style: TextStyle(fontSize: 15, color: c.muted),
            ),
          for (final d in state.devices)
            Panel(
              padding: EdgeInsets.zero,
              child: ListTile(
                key: Key('device-${d.id}'),
                title: Text(d.name),
                subtitle: Text(
                  d.lastSeenAt == null
                      ? 'Sin conectarse'
                      : 'Última vez ${_hhmm(d.lastSeenAt!)}',
                ),
                trailing: IconButton(
                  key: Key('device-remove-${d.id}'),
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => controller.remove(d.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Aviso en el inicio de la caja cuando una comanda de un mesero no salio
/// (RF-011-07).
class PrincipalFailuresBanner extends ConsumerWidget {
  const PrincipalFailuresBanner({required this.staff, super.key});

  final Staff staff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failures = ref.watch(principalProvider.select((s) => s.failures));
    if (failures.isEmpty) {
      return const SizedBox.shrink();
    }
    return StatusNotice(
      key: const Key('principal-banner'),
      icon: Icons.print_disabled_outlined,
      title:
          'No salió una comanda en '
          '${failures.map((f) => f.printer).toSet().join(', ')}.',
      action: TextButton(
        onPressed: ref.read(principalProvider.notifier).retry,
        child: const Text('Reimprimir'),
      ),
    );
  }
}
