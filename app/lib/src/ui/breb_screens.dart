import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/breb_models.dart';
import '../features/breb/breb_waiter.dart';
import '../features/breb/sms_reader.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import 'theme/cartica_theme.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/order_tile.dart';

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
            child: const Text('Sí, ya pagó'),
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
    if (wait == null) {
      return const CarticaScaffold(
        title: 'Bre-B',
        child: Center(child: Text('Esta espera ya no existe.')),
      );
    }
    final waiting = wait.status == BrebWaitStatus.waiting;
    final code = waiting && config != null ? _code(config) : null;
    final side = _status(wait, reader.enabled);
    return CarticaScaffold(
      title: 'Bre-B · ${wait.orderNumber}',
      child: LayoutBuilder(
        builder: (context, size) {
          final wide = size.maxWidth >= wideBreakpoint;
          return SingleChildScrollView(
            padding: EdgeInsets.all(wide ? 32 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: code == null ? 560 : 1140,
                ),
                child: wide && code != null
                    ? Row(
                        children: [
                          Expanded(child: code),
                          const SizedBox(width: 48),
                          Expanded(child: side),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 16,
                        children: [?code, side],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// QR y llave del comercio, para que el cliente pague.
  Widget _code(BrebConfig config) {
    final c = CarticaColors.of(context);
    final qr = config.qrBytes;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Column(
        spacing: 16,
        children: [
          if (qr != null)
            Image.memory(
              qr,
              key: const Key('breb-qr'),
              width: 260,
              height: 260,
              filterQuality: FilterQuality.none,
              semanticLabel: 'QR de Bre-B del comercio',
            ),
          if (config.key != null)
            SelectableText(
              'Llave: ${config.key}',
              key: const Key('breb-key'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
        ],
      ),
    );
  }

  Widget _status(BrebWait wait, bool readsSms) {
    final c = CarticaColors.of(context);
    final expired = BrebMatcher.expired(wait, ref.read(clockProvider)());
    void leave({required bool paid}) {
      ref.read(brebWaiterProvider.notifier).cancel(wait.id);
      Navigator.of(context).pop(paid);
    }

    Widget notice(
      String title,
      IconData icon, {
      required Color back,
      required Color ink,
      String? body,
    }) => Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: ink, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  key: const Key('breb-status'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                if (body != null)
                  Text(body, style: TextStyle(fontSize: 14, color: ink)),
              ],
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(
          wait.status == BrebWaitStatus.paid ? 'Pagó' : 'El cliente paga',
          style: TextStyle(fontSize: 17, color: c.muted),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: MoneyText(
            wait.amount,
            key: const Key('breb-amount'),
            size: isWide(context) ? 60 : 40,
          ),
        ),
        ...switch (wait.status) {
          BrebWaitStatus.waiting => [
            if (expired)
              notice(
                'Pasaron 15 minutos: un SMS ya no confirma este cobro. '
                'Revisa el banco y confirma a mano.',
                Icons.info_outline,
                back: c.warnTint,
                ink: c.warnInk,
              )
            else
              notice(
                readsSms
                    ? 'Esperando el SMS del banco...'
                    : 'Esperando el pago',
                Icons.schedule,
                back: c.brandTint,
                ink: c.brandText,
                body: readsSms
                    ? 'Se confirma solo. Puedes seguir vendiendo mientras '
                          'tanto.'
                    : 'Si un celular pasa los SMS a la caja, se confirma '
                          'solo; si no, confirma a mano.',
              ),
            FilledButton(
              key: const Key('breb-manual'),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
              onPressed: _manual,
              child: const Text('Ya pagó, confirmar a mano'),
            ),
            OutlinedButton(
              key: const Key('breb-cancel'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
              onPressed: () => leave(paid: false),
              child: const Text('Cobrar de otra forma'),
            ),
          ],
          BrebWaitStatus.paid => [
            notice(
              wait.bySms ? 'Pago confirmado por SMS' : 'Pago confirmado a mano',
              Icons.check_circle_outline,
              back: c.okTint,
              ink: c.ok,
              body: wait.message,
            ),
            if (wait.ambiguous)
              Text(
                'Había otro cobro esperando el mismo valor. Revisa en el '
                'banco que este sea el pago correcto.',
                key: const Key('breb-ambiguous'),
                style: TextStyle(fontSize: 16, color: c.warnInk),
              ),
            FilledButton(
              key: const Key('breb-done'),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
              onPressed: () => leave(paid: true),
              child: const Text('Listo'),
            ),
          ],
          BrebWaitStatus.failed => [
            notice(
              wait.message ?? 'No se pudo cobrar.',
              Icons.error_outline,
              back: c.brandTint,
              ink: c.brandText,
            ),
            OutlinedButton(
              key: const Key('breb-cancel'),
              onPressed: () => leave(paid: false),
              child: const Text('Volver'),
            ),
          ],
        },
      ],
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
                    '${w.ambiguous ? '. Revísalo en el banco.' : ''}',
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
