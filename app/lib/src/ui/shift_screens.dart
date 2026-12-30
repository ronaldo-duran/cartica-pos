import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/orders/order_repository.dart' show OrderView, brebSplit;
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../features/shift/shift_repository.dart';
import '../money/cop.dart';
import '../money/payment_method.dart';
import 'breb_screens.dart';
import 'order_screens.dart';
import 'principal_screen.dart';
import 'printers_screen.dart';
import 'theme/cartica_theme.dart';
import 'widgets/action_tile.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/form_body.dart';
import 'widgets/keypad.dart';
import 'widgets/order_tile.dart';
import 'widgets/pill_button.dart';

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
    final tools = [
      if (open != null)
        ActionTile(
          key: const Key('cash-move'),
          icon: Icons.swap_horiz,
          label: 'Entrada o salida de efectivo',
          onTap: () => _push(context, CashMovementScreen(staff: staff)),
        ),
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
    ];
    if (open == null) {
      return FormBody(
        children: [
          Text(
            'El turno está cerrado. Ábrelo desde Mesas para vender.',
            key: const Key('shift-closed'),
            style: TextStyle(fontSize: 16, color: c.ink),
          ),
          Column(children: tools),
        ],
      );
    }
    final summary = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            'Turno abierto desde las ${_hhmm(open.openedAt)} · '
            'base ${formatCop(open.openingCash)}',
            key: const Key('shift-open'),
            style: TextStyle(fontSize: 14, color: c.muted),
          ),
          if (ref.watch(shiftSummaryProvider(open.id)).value case final s?) ...[
            SummaryRow('Vendido', s.totalSales, size: 28),
            SummaryRow('Entradas', s.cashIn),
            SummaryRow('Salidas', s.cashOut),
          ],
        ],
      ),
    );
    final close = FilledButton(
      key: const Key('close-shift'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 60),
        backgroundColor: c.ink,
      ),
      onPressed: () =>
          _push(context, CloseShiftScreen(staff: staff, shiftId: open.id)),
      child: const Text('Cerrar turno'),
    );
    return LayoutBuilder(
      builder: (context, size) {
        if (size.maxWidth < 800) {
          return FormBody(
            children: [
              summary,
              Column(
                children: [
                  ActionTile(
                    key: const Key('paid-orders'),
                    icon: Icons.receipt_outlined,
                    label: 'Cobrados en este turno',
                    onTap: () => _push(
                      context,
                      PaidOrdersScreen(staff: staff, shiftId: open.id),
                    ),
                  ),
                  ...tools,
                ],
              ),
              close,
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                        child: Text(
                          'Cobrados en este turno',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                      ),
                      Expanded(
                        child: PaidOrdersList(staff: staff, shiftId: open.id),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              SizedBox(
                width: 370,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            summary,
                            const SizedBox(height: 14),
                            ...tools,
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    close,
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Un concepto y su valor.
class SummaryRow extends StatelessWidget {
  const SummaryRow(this.label, this.amount, {this.size = 18, super.key});

  final String label;
  final int amount;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 6,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 16,
            color: CarticaColors.of(context).muted,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        flex: 5,
        child: Align(
          alignment: Alignment.centerRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: MoneyText(amount, size: size),
          ),
        ),
      ),
    ],
  );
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
    return CarticaScaffold(
      title: 'Mover efectivo',
      child: FormBody(
        maxWidth: 560,
        children: [
          Row(
            key: const Key('cash-direction'),
            spacing: 8,
            children: [
              for (final (direction, label) in const [
                (CashDirection.cashOut, 'Salida'),
                (CashDirection.cashIn, 'Entrada'),
              ])
                Expanded(
                  child: PillButton(
                    label: label,
                    selected: direction == _direction,
                    onPressed: () => setState(() => _direction = direction),
                  ),
                ),
            ],
          ),
          TextField(
            key: const Key('cash-amount'),
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: [CopInputFormatter()],
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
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
          if (_error != null) ErrorText(_error!, key: const Key('cash-error')),
          FilledButton(
            key: const Key('cash-save'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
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

  /// Pedidos de este turno que siguen abiertos: impiden cerrar (RF-018-11).
  var _open = const <OrderView>[];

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
    final open = await _openOrders();
    if (!mounted) {
      return;
    }
    setState(() {
      _summary = summary;
      _breb = breb;
      _open = open;
      // Transferencias y datafono se verifican contra el extracto: se
      // proponen igual a lo esperado.
      for (final m in PaymentMethod.values.skip(1)) {
        _counted[m]!.text = groupCop(summary.expected(m));
      }
    });
  }

  Future<List<OrderView>> _openOrders() async => [
    for (final o in await ref.read(orderRepositoryProvider).openOrders())
      if (o.shiftId == widget.shiftId) o,
  ];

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
      // Un mesero pudo abrir un pedido mientras se contaba.
      final open = await _openOrders();
      if (mounted) {
        setState(() {
          _error = open.isEmpty ? e.message : null;
          _open = open;
        });
      }
    }
  }

  Future<void> _carry() async {
    await ref
        .read(orderRepositoryProvider)
        .carryOver(staff: widget.staff, shiftId: widget.shiftId);
    final open = await _openOrders();
    if (mounted) {
      setState(() {
        _open = open;
        _error = null;
      });
    }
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
      const SnackBar(content: Text('Resumen copiado. Pégalo en WhatsApp.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final closing = _closing;
    return CarticaScaffold(
      title: closing == null ? 'Cerrar turno' : 'Turno cerrado',
      child: summary == null
          ? const Center(child: CircularProgressIndicator())
          : FormBody(
              maxWidth: 1100,
              children: [
                if (closing == null && _open.isNotEmpty) _openNotice(),
                LayoutBuilder(
                  builder: (context, size) {
                    final methods = _methods(summary, closing);
                    final side = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [_totals(summary), ..._actions(closing)],
                    );
                    return size.maxWidth < 760
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 14,
                            children: [methods, side],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 20,
                            children: [
                              Expanded(child: methods),
                              SizedBox(width: 320, child: side),
                            ],
                          );
                  },
                ),
              ],
            ),
    );
  }

  Widget _openNotice() {
    final c = CarticaColors.of(context);
    final n = _open.length;
    final total = formatCop(_open.fold(0, (sum, o) => sum + o.total));
    return Container(
      key: const Key('close-open-orders'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.warnTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                n == 1
                    ? 'Queda 1 pedido abierto por $total'
                    : 'Quedan $n pedidos abiertos por $total',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: c.warnInk,
                ),
              ),
              Text(
                'Cóbralos o pásalos al siguiente turno para poder cerrar.',
                style: TextStyle(fontSize: 15, color: c.warnInk),
              ),
            ],
          ),
          FilledButton(
            key: const Key('carry-over'),
            style: FilledButton.styleFrom(backgroundColor: c.warnInk),
            onPressed: _carry,
            child: const Text('Pasar al siguiente turno'),
          ),
        ],
      ),
    );
  }

  /// Esperado, contado y diferencia de cada medio, mientras se cuenta.
  Widget _methods(ShiftSummary summary, ShiftClosing? closing) {
    final c = CarticaColors.of(context);
    return Panel(
      key: Key(closing == null ? 'close-count' : 'close-result'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final m in PaymentMethod.values) ...[
            if (m != PaymentMethod.values.first) const Divider(height: 25),
            _method(m, summary.expected(m), closing),
          ],
          if (_breb case (:final sms, :final manual) when sms + manual > 0)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Bre-B: $sms por SMS · $manual a mano',
                key: const Key('close-breb-split'),
                style: TextStyle(fontSize: 14, color: c.muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _method(PaymentMethod m, int expected, ShiftClosing? closing) {
    final c = CarticaColors.of(context);
    final counted = closing?.counted[m] ?? parseCop(_counted[m]!.text);
    final difference = counted == null ? null : counted - expected;
    final (text, color) = switch (difference) {
      null => ('Falta contar', c.muted),
      0 => ('Cuadra', c.ok),
      final d when d < 0 => ('Faltan ${formatCop(-d)}', c.brandText),
      final d => ('Sobran ${formatCop(d)}', c.warnInk),
    };
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                m.label,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              Text(
                'Esperado: ${formatCop(expected)}',
                style: TextStyle(fontSize: 14, color: c.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: isWide(context) ? 200 : 150,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (closing == null)
                TextField(
                  key: Key('counted-${m.name}'),
                  controller: _counted[m],
                  keyboardType: TextInputType.number,
                  inputFormatters: [CopInputFormatter()],
                  textAlign: TextAlign.right,
                  onChanged: (_) => setState(() => _error = null),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Contado',
                    prefixText: r'$ ',
                  ),
                )
              else
                MoneyText(counted ?? 0, size: 20),
              const SizedBox(height: 4),
              Text(
                text,
                key: Key('difference-${m.name}'),
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _totals(ShiftSummary s) => Panel(
    child: Column(
      spacing: 10,
      children: [
        SummaryRow('Vendido', s.totalSales),
        const Divider(),
        SummaryRow('Base', s.openingCash),
        SummaryRow('Ventas en efectivo', s.sales[PaymentMethod.cash] ?? 0),
        SummaryRow('Entradas', s.cashIn),
        SummaryRow('Salidas', -s.cashOut),
        const Divider(),
        SummaryRow('Debe haber', s.expected(PaymentMethod.cash), size: 24),
      ],
    ),
  );

  List<Widget> _actions(ShiftClosing? closing) => [
    if (closing == null) ...[
      if (_error != null) ErrorText(_error!, key: const Key('close-error')),
      FilledButton(
        key: const Key('close-confirm'),
        style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
        onPressed: _open.isEmpty ? _close : null,
        child: const Text('Cerrar turno'),
      ),
    ] else ...[
      OutlinedButton.icon(
        key: const Key('close-copy'),
        icon: const Icon(Icons.copy),
        label: const Text('Copiar resumen para WhatsApp'),
        onPressed: () => _copySummary(closing),
      ),
      FilledButton(
        key: const Key('close-done'),
        style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Listo'),
      ),
    ],
  ];
}
