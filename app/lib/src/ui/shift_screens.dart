import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart' show brebSplit;
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../features/shift/shift_repository.dart';
import '../money/cop.dart';
import '../money/payment_method.dart';
import 'floor_plan.dart';
import 'order_screens.dart';
import 'sync_status_bar.dart';
import 'update_banner.dart';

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

/// Estado del turno en el inicio de la caja (HU-006-01).
class ShiftPanel extends ConsumerStatefulWidget {
  const ShiftPanel({required this.staff, super.key});

  final Staff staff;

  @override
  ConsumerState<ShiftPanel> createState() => _ShiftPanelState();
}

class _ShiftPanelState extends ConsumerState<ShiftPanel> {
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
    final shift = ref.watch(currentShiftProvider);
    final mustUpdate = ref.watch(mustUpdateProvider);
    if (!canHandleCash(widget.staff.role)) {
      return const Text('Tu rol no abre ni cierra turnos.');
    }
    return switch (shift) {
      AsyncData(value: null) => SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No hay turno abierto. Para vender, abre uno.'),
            const SizedBox(height: 8),
            TextField(
              key: const Key('opening-cash'),
              controller: _base,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Base en efectivo',
                prefixText: r'$ ',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('open-shift'),
              icon: const Icon(Icons.lock_open),
              label: const Text('Abrir turno'),
              onPressed: _open,
            ),
          ],
        ),
      ),
      AsyncData(value: final OpenShift open) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Turno abierto desde las ${_hhmm(open.openedAt)} · '
            'base ${formatCop(open.openingCash)}',
            key: const Key('shift-open'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('new-order'),
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Nuevo pedido'),
            style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
            onPressed: mustUpdate
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NewOrderScreen(staff: widget.staff),
                      ),
                    );
                    ref.invalidate(openOrdersProvider);
                  },
          ),
          if ((ref.watch(floorProvider).value ?? const []).isNotEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('open-tables'),
              icon: const Icon(Icons.table_restaurant),
              label: const Text('Mesas'),
              onPressed: mustUpdate
                  ? null
                  : () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NewOrderScreen(
                            staff: widget.staff,
                            initialKind: OrderKind.table,
                          ),
                        ),
                      );
                      ref.invalidate(openOrdersProvider);
                    },
            ),
          ],
          const SizedBox(height: 12),
          OpenOrdersList(staff: widget.staff),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('paid-orders'),
                icon: const Icon(Icons.receipt),
                label: const Text('Cobrados'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PaidOrdersScreen(staff: widget.staff, shiftId: open.id),
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('cash-move'),
                icon: const Icon(Icons.swap_vert),
                label: const Text('Entrada o salida de efectivo'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CashMovementScreen(staff: widget.staff),
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('close-shift'),
                icon: const Icon(Icons.lock),
                label: const Text('Cerrar turno'),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CloseShiftScreen(
                        staff: widget.staff,
                        shiftId: open.id,
                      ),
                    ),
                  );
                  ref.invalidate(currentShiftProvider);
                },
              ),
            ],
          ),
        ],
      ),
      AsyncError(:final error) => Text('No se pudo leer el turno: $error'),
      _ => const CircularProgressIndicator(),
    };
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
