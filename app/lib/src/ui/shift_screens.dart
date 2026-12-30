import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/orders/order_repository.dart' show brebSplit;
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../features/shift/shift_repository.dart';
import '../money/cop.dart';
import '../money/payment_method.dart';
import 'breb_screens.dart';
import 'order_screens.dart';
import 'principal_screen.dart';
import 'printers_screen.dart';
import 'sync_status_bar.dart';
import 'theme/cartica_theme.dart';
import 'widgets/action_tile.dart';
import 'widgets/keypad.dart';

final currentShiftProvider = FutureProvider.autoDispose<OpenShift?>(
  (ref) => ref.watch(shiftRepositoryProvider).current(),
);

String _hhmm(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

void _toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Abrir el turno con la base en efectivo (HU-006-01).
class OpenShiftView extends ConsumerStatefulWidget {
  const OpenShiftView({required this.staff, super.key});

  final Staff staff;

  @override
  ConsumerState<OpenShiftView> createState() => _OpenShiftViewState();
}

class _OpenShiftViewState extends ConsumerState<OpenShiftView> {
  final _base = TextEditingController(text: '0');
  String? _error;

  @override
  void dispose() {
    _base.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final amount = parseCop(_base.text);
    if (amount == null) {
      setState(() => _error = 'Escribe la base en pesos, sin decimales.');
      return;
    }
    try {
      await ref
          .read(shiftRepositoryProvider)
          .open(staff: widget.staff, openingCash: amount);
      ref.invalidate(currentShiftProvider);
    } on ShiftException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Hola, ${widget.staff.name}. ¿Con cuánto efectivo empiezas?',
          key: const Key('welcome'),
          style: TextStyle(
            fontSize: isWide(context) ? 34 : 24,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: c.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'No hay turno abierto. Cuenta lo que hay en el cajón para abrirlo: '
          'al cerrar, la caja lo tiene en cuenta para el cuadre.',
          style: TextStyle(fontSize: 16, color: c.muted),
        ),
        const SizedBox(height: 20),
        TextField(
          key: const Key('opening-cash'),
          controller: _base,
          keyboardType: TextInputType.number,
          inputFormatters: [CopInputFormatter()],
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            color: c.ink,
          ),
          decoration: InputDecoration(
            labelText: 'Base en efectivo',
            prefixText: r'$ ',
            errorText: _error,
          ),
          onSubmitted: (_) => _open(),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('open-shift'),
          style: FilledButton.styleFrom(minimumSize: const Size(200, 64)),
          onPressed: _open,
          child: const Text('Abrir turno'),
        ),
      ],
    );
    final keypad = MoneyKeypad(
      keyHeight: isWide(context) ? 72 : 60,
      onDigits: (d) => setState(() {
        _error = null;
        typeMoney(_base, d);
      }),
      onErase: () => setState(() => eraseMoney(_base)),
    );
    return LayoutBuilder(
      builder: (context, size) => SingleChildScrollView(
        padding: EdgeInsets.all(size.maxWidth >= wideBreakpoint ? 40 : 16),
        child: Center(
          child: size.maxWidth >= wideBreakpoint
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: form),
                      const SizedBox(width: 48),
                      SizedBox(width: 340, child: keypad),
                    ],
                  ),
                )
              : Column(children: [form, const SizedBox(height: 16), keypad]),
        ),
      ),
    );
  }
}

/// Todo lo del turno en un solo sitio: cobrados, efectivo, cierre y, para el
/// dueno, impresoras y caja principal (RF-018-10).
class ShiftView extends ConsumerWidget {
  const ShiftView({required this.staff, super.key});

  final Staff staff;

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(currentShiftProvider);
    if (!shift.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final open = shift.value;
    final c = CarticaColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (open == null) ...[
          Text(
            'El turno está cerrado. Ábrelo desde Mesas para vender.',
            key: const Key('shift-closed'),
            style: TextStyle(fontSize: 16, color: c.ink),
          ),
          const SizedBox(height: 16),
        ] else ...[
          Text(
            'Turno abierto desde las ${_hhmm(open.openedAt)} · '
            'base ${formatCop(open.openingCash)}',
            key: const Key('shift-open'),
            style: TextStyle(fontSize: 16, color: c.ink),
          ),
          const SizedBox(height: 16),
          ActionTile(
            key: const Key('paid-orders'),
            icon: Icons.receipt_outlined,
            label: 'Cobrados en este turno',
            onTap: () => _push(
              context,
              PaidOrdersScreen(staff: staff, shiftId: open.id),
            ),
          ),
          ActionTile(
            key: const Key('cash-move'),
            icon: Icons.swap_horiz,
            label: 'Entrada o salida de efectivo',
            onTap: () => _push(context, CashMovementScreen(staff: staff)),
          ),
          ActionTile(
            key: const Key('close-shift'),
            icon: Icons.lock_outline,
            label: 'Cerrar turno',
            onTap: () => _push(
              context,
              CloseShiftScreen(staff: staff, shiftId: open.id),
            ),
          ),
        ],
        if (staff.role == 'owner') ...[
          ActionTile(
            key: const Key('open-printers'),
            icon: Icons.print_outlined,
            label: 'Impresoras',
            onTap: () => _push(context, const PrintersScreen()),
          ),
          ActionTile(
            key: const Key('open-principal'),
            icon: Icons.wifi_tethering,
            label: 'Caja principal y meseros',
            onTap: () => _push(context, PrincipalScreen(staff: staff)),
          ),
          const SmsReaderSwitch(forwarding: false),
        ],
      ],
    );
  }
}

/// Entrada o salida de efectivo con motivo (HU-006-02).
class CashMovementScreen extends ConsumerStatefulWidget {
  const CashMovementScreen({required this.staff, super.key});

  final Staff staff;

  @override
  ConsumerState<CashMovementScreen> createState() => _CashMovementState();
}

class _CashMovementState extends ConsumerState<CashMovementScreen> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  var _direction = CashDirection.cashOut;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseCop(_amount.text);
    if (amount == null) {
      setState(() => _error = 'Escribe el valor en pesos, sin decimales.');
      return;
    }
    try {
      await ref
          .read(shiftRepositoryProvider)
          .moveCash(
            staff: widget.staff,
            direction: _direction,
            amount: amount,
            reason: _reason.text,
          );
      if (mounted) {
        _toast(context, 'Movimiento guardado');
        Navigator.of(context).pop();
      }
    } on ShiftException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      appBar: AppBar(title: const Text('Movimiento de efectivo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<CashDirection>(
            key: const Key('cash-direction'),
            segments: const [
              ButtonSegment(
                value: CashDirection.cashOut,
                label: Text('Salida'),
                icon: Icon(Icons.arrow_upward),
              ),
              ButtonSegment(
                value: CashDirection.cashIn,
                label: Text('Entrada'),
                icon: Icon(Icons.arrow_downward),
              ),
            ],
            selected: {_direction},
            onSelectionChanged: (s) => setState(() => _direction = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('cash-amount'),
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Valor',
              prefixText: r'$ ',
            ),
          ),
          TextField(
            key: const Key('cash-reason'),
            controller: _reason,
            maxLength: 120,
            decoration: const InputDecoration(
              labelText: 'Motivo',
              hintText: 'Pago al proveedor de gaseosas',
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              key: const Key('cash-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('cash-save'),
            onPressed: _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

/// Cierre con efectivo contado y cuadre por medio de pago (HU-006-04).
class CloseShiftScreen extends ConsumerStatefulWidget {
  const CloseShiftScreen({
    required this.staff,
    required this.shiftId,
    super.key,
  });

  final Staff staff;
  final String shiftId;

  @override
  ConsumerState<CloseShiftScreen> createState() => _CloseShiftState();
}

class _CloseShiftState extends ConsumerState<CloseShiftScreen> {
  final _counted = {
    for (final m in PaymentMethod.values) m: TextEditingController(),
  };
  ShiftSummary? _summary;
  ({int sms, int manual})? _breb;
  ShiftClosing? _closing;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final summary = await ref
        .read(shiftRepositoryProvider)
        .summary(widget.shiftId);
    final breb = await brebSplit(ref.read(databaseProvider), widget.shiftId);
    if (!mounted) {
      return;
    }
    setState(() {
      _summary = summary;
      _breb = breb;
      // Transferencias y datafono se verifican contra el extracto: se
      // proponen igual a lo esperado.
      for (final m in PaymentMethod.values.skip(1)) {
        _counted[m]!.text = summary.expected(m).toString();
      }
    });
  }

  @override
  void dispose() {
    for (final c in _counted.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _close() async {
    final counted = <PaymentMethod, int>{};
    for (final entry in _counted.entries) {
      final value = parseCop(entry.value.text);
      if (value == null) {
        setState(
          () => _error =
              'Escribe lo contado en ${entry.key.label.toLowerCase()}.',
        );
        return;
      }
      counted[entry.key] = value;
    }
    try {
      final closing = await ref
          .read(shiftRepositoryProvider)
          .close(staff: widget.staff, counted: counted);
      setState(() {
        _closing = closing;
        _error = null;
      });
    } on ShiftException catch (e) {
      setState(() {
        _error = e.message;
        _canCarry = e.message.contains('pedido');
      });
    }
  }

  var _canCarry = false;

  Future<void> _carry() async {
    await ref
        .read(orderRepositoryProvider)
        .carryOver(staff: widget.staff, shiftId: widget.shiftId);
    setState(() {
      _canCarry = false;
      _error = null;
    });
  }

  Future<void> _copySummary(ShiftClosing closing) async {
    final messenger = ScaffoldMessenger.of(context);
    final info = await ref.read(localStoreProvider).registerInfo();
    final text = closing.asText(
      info?.registerName ?? 'la caja',
      ref.read(clockProvider)().toLocal(),
    );
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(
      const SnackBar(content: Text('Resumen copiado. Pegalo en WhatsApp.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final closing = _closing;
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      appBar: AppBar(
        title: Text(closing == null ? 'Cerrar turno' : 'Turno cerrado'),
      ),
      body: summary == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Base: ${formatCop(summary.openingCash)}'),
                Text('Entradas: ${formatCop(summary.cashIn)}'),
                Text('Salidas: ${formatCop(summary.cashOut)}'),
                Text('Ventas: ${formatCop(summary.totalSales)}'),
                if (_breb case (:final sms, :final manual)
                    when sms + manual > 0)
                  Text(
                    'Bre-B: $sms por SMS · $manual a mano',
                    key: const Key('close-breb-split'),
                  ),
                const Divider(),
                if (closing == null) ...[
                  for (final m in PaymentMethod.values)
                    TextField(
                      key: Key('counted-${m.name}'),
                      controller: _counted[m],
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: '${m.label} contado',
                        helperText:
                            'Esperado: ${formatCop(summary.expected(m))}',
                        prefixText: r'$ ',
                      ),
                    ),
                  if (_error != null)
                    Text(
                      _error!,
                      key: const Key('close-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_canCarry)
                    TextButton(
                      key: const Key('carry-over'),
                      onPressed: _carry,
                      child: const Text('Pasar los pedidos al siguiente turno'),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('close-confirm'),
                    onPressed: _close,
                    child: const Text('Cerrar turno'),
                  ),
                ] else ...[
                  Table(
                    key: const Key('close-result'),
                    children: [
                      const TableRow(
                        children: [
                          Text('Medio'),
                          Text('Esperado'),
                          Text('Contado'),
                          Text('Diferencia'),
                        ],
                      ),
                      for (final m in PaymentMethod.values)
                        TableRow(
                          children: [
                            Text(m.label),
                            Text(formatCop(summary.expected(m))),
                            Text(formatCop(closing.counted[m] ?? 0)),
                            Text(
                              formatCop(closing.difference(m)),
                              key: Key('difference-${m.name}'),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('close-copy'),
                    icon: const Icon(Icons.copy),
                    label: const Text('Copiar resumen para WhatsApp'),
                    onPressed: () => _copySummary(closing),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const Key('close-done'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Listo'),
                  ),
                ],
              ],
            ),
    );
  }
}
