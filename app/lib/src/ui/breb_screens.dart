import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/breb_models.dart';
import '../features/breb/breb_waiter.dart';
import '../features/breb/sms_reader.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';

/// Llave y QR de Bre-B que llegaron con la carta; null si no cobra asi.
final brebConfigProvider = FutureProvider.autoDispose<BrebConfig?>(
  (ref) => ref.watch(menuRepositoryProvider).brebConfig(),
);

/// Interruptor del lector de SMS (RF-014-05). Solo aparece en Android.
class SmsReaderSwitch extends ConsumerWidget {
  const SmsReaderSwitch({required this.forwarding, super.key});

  /// true en el celular emparejado: reenvia a la caja en vez de confirmar.
  final bool forwarding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reader = ref.watch(smsReaderProvider);
    if (!reader.supported) {
      return const SizedBox.shrink();
    }
    final error = reader.error;
    return SwitchListTile(
      key: const Key('sms-reader'),
      value: reader.enabled,
      title: Text(
        forwarding
            ? 'Pasar a la caja los SMS de pago Bre-B'
            : 'Confirmar pagos Bre-B con el SMS del banco',
      ),
      subtitle: Text(
        error ??
            (reader.pending > 0
                ? '${reader.pending} SMS por pasar a la caja.'
                : 'Lee solo los SMS de los remitentes de tu banco que '
                      'configuraste en el panel. El texto no se guarda.'),
      ),
      onChanged: (on) => on
          ? ref.read(smsReaderProvider.notifier).enable()
          : ref.read(smsReaderProvider.notifier).disable(),
    );
  }
}

/// Muestra el QR o la llave y espera el SMS del banco (HU-014-01). El
/// cajero puede confirmar a mano o cancelar (RF-014-04).
class BrebWaitScreen extends ConsumerStatefulWidget {
  const BrebWaitScreen({required this.waitId, super.key});

  final String waitId;

  @override
  ConsumerState<BrebWaitScreen> createState() => _BrebWaitState();
}

class _BrebWaitState extends ConsumerState<BrebWaitScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Para mostrar cuando vence la espera de 15 minutos.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _manual() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar a mano'),
        content: const Text(
          'Confirma solo si viste el pago en tu banco o en el celular del '
          'cliente. Queda marcado como confirmado a mano en el cierre.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            key: const Key('breb-manual-ok'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Si, ya pago'),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      await ref
          .read(brebWaiterProvider.notifier)
          .confirmManually(widget.waitId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = ref
        .watch(brebWaiterProvider)
        .where((w) => w.id == widget.waitId)
        .firstOrNull;
    final config = ref.watch(brebConfigProvider).value;
    final reader = ref.watch(smsReaderProvider);
    final theme = Theme.of(context);
    if (wait == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bre-B')),
        body: const Center(child: Text('Esta espera ya no existe.')),
      );
    }
    final expired = BrebMatcher.expired(wait, ref.read(clockProvider)());
    final qr = config?.qrBytes;
    return Scaffold(
      appBar: AppBar(title: Text('Bre-B · ${wait.orderNumber}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            formatCop(wait.amount),
            key: const Key('breb-amount'),
            textAlign: TextAlign.center,
            style: theme.textTheme.displaySmall,
          ),
          const SizedBox(height: 12),
          if (wait.status == BrebWaitStatus.waiting) ...[
            if (qr != null)
              Center(
                child: Image.memory(
                  qr,
                  key: const Key('breb-qr'),
                  width: 240,
                  height: 240,
                  filterQuality: FilterQuality.none,
                  semanticLabel: 'QR de Bre-B del comercio',
                ),
              ),
            if (config?.key != null)
              SelectableText(
                'Llave: ${config!.key}',
                key: const Key('breb-key'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
            const SizedBox(height: 16),
            Text(
              expired
                  ? 'Pasaron 15 minutos: un SMS ya no confirma este cobro. '
                        'Revisa el banco y confirma a mano.'
                  : reader.enabled
                  ? 'Esperando el SMS del banco...'
                  : 'Esperando el pago. Si un celular pasa los SMS a la '
                        'caja, se confirma solo; si no, confirma a mano.',
              key: const Key('breb-status'),
              textAlign: TextAlign.center,
            ),
            if (!expired) ...[
              const SizedBox(height: 8),
              const Icon(Icons.hourglass_top, size: 40),
            ],
            const SizedBox(height: 24),
            FilledButton.tonal(
              key: const Key('breb-manual'),
              onPressed: _manual,
              child: const Text('Ya pago: confirmar a mano'),
            ),
            TextButton(
              key: const Key('breb-cancel'),
              onPressed: () {
                ref.read(brebWaiterProvider.notifier).cancel(wait.id);
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancelar y cobrar de otra forma'),
            ),
          ] else if (wait.status == BrebWaitStatus.paid) ...[
            Icon(
              Icons.check_circle,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            Text(
              wait.bySms ? 'Pago confirmado por SMS' : 'Pago confirmado a mano',
              key: const Key('breb-status'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            if (wait.ambiguous)
              Text(
                'Habia otro cobro esperando el mismo valor. Revisa en el '
                'banco que este sea el pago correcto.',
                key: const Key('breb-ambiguous'),
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.tertiary),
              ),
            if (wait.message != null)
              Text(wait.message!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('breb-done'),
              onPressed: () {
                ref.read(brebWaiterProvider.notifier).cancel(wait.id);
                Navigator.of(context).pop(true);
              },
              child: const Text('Listo'),
            ),
          ] else ...[
            Text(
              wait.message ?? 'No se pudo cobrar.',
              key: const Key('breb-status'),
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            TextButton(
              key: const Key('breb-cancel'),
              onPressed: () {
                ref.read(brebWaiterProvider.notifier).cancel(wait.id);
                Navigator.of(context).pop(false);
              },
              child: const Text('Volver'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cobros Bre-B que siguen esperando o que se confirmaron mientras el
/// cajero hacia otra cosa (RF-014-03).
class BrebWaitsBanner extends ConsumerWidget {
  const BrebWaitsBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waits = ref.watch(brebWaiterProvider);
    if (waits.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        for (final w in waits)
          MaterialBanner(
            key: Key('breb-banner-${w.orderNumber}'),
            content: Text(switch (w.status) {
              BrebWaitStatus.waiting =>
                '${w.orderNumber}: esperando Bre-B por ${formatCop(w.amount)}',
              BrebWaitStatus.paid =>
                '${w.orderNumber}: Bre-B confirmado'
                    '${w.bySms ? ' por SMS' : ' a mano'}'
                    '${w.ambiguous ? '. Revisalo en el banco.' : ''}',
              BrebWaitStatus.failed =>
                '${w.orderNumber}: ${w.message ?? 'no se pudo cobrar'}',
            }),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<bool>(
                    builder: (_) => BrebWaitScreen(waitId: w.id),
                  ),
                ),
                child: const Text('Ver'),
              ),
            ],
          ),
      ],
    );
  }
}
