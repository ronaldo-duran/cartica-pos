import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/breb/breb_waiter.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import '../money/payment_method.dart';
import 'breb_screens.dart';
import 'print_feedback.dart';
import 'printers_screen.dart';
import 'theme/cartica_theme.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/keypad.dart';
import 'widgets/order_tile.dart';
import 'widgets/pill_button.dart';

/// Tres valores redondos que cubren [due]: el total hacia arriba a 5.000,
/// 10.000, 20.000, 50.000 y 100.000, sin repetir ni incluir el exacto. Si
/// salen mas, los dos menores y el mayor (plan 018, seccion 3).
List<int> cashShortcuts(int due) {
  if (due <= 0) {
    return const [];
  }
  final values = <int>{
    for (final step in const [5000, 10000, 20000, 50000, 100000])
      (due + step - 1) ~/ step * step,
  }..remove(due);
  final sorted = values.toList()..sort();
  return sorted.length <= 3 ? sorted : [sorted[0], sorted[1], sorted.last];
}

/// Cobro con uno o varios medios y vueltas en grande (HU-003-03,
/// HU-018-03).
class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({required this.staff, required this.order, super.key});

  final Staff staff;
  final OrderView order;

  @override
  ConsumerState<PayScreen> createState() => _PayState();
}

class _PayState extends ConsumerState<PayScreen> {
  late final _fields = {
    for (final m in PaymentMethod.values)
      m: TextEditingController(
        text: m == PaymentMethod.cash ? groupCop(widget.order.total) : '0',
      ),
  };
  final _focus = {for (final m in PaymentMethod.values) m: FocusNode()};
  var _active = PaymentMethod.cash;

  /// La siguiente tecla reemplaza el valor en vez de seguirlo.
  var _fresh = true;

  /// Los medios cuyo valor escribio la persona; los demas los propone la
  /// caja y los puede cambiar.
  final _edited = <PaymentMethod>{};
  var _busy = false;
  String? _error;

  int get _total => widget.order.total;

  @override
  void initState() {
    super.initState();
    for (final MapEntry(key: m, value: node) in _focus.entries) {
      node.addListener(() {
        if (node.hasFocus && _active != m) {
          _select(m);
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  int _value(PaymentMethod m) => parseCop(_fields[m]!.text) ?? 0;

  void _put(PaymentMethod m, int value) =>
      _fields[m]!.text = groupCop(value < 0 ? 0 : value);

  Iterable<PaymentMethod> get _others =>
      PaymentMethod.values.where((m) => m != PaymentMethod.cash);

  int get _nonCash => _others.fold(0, (sum, m) => sum + _value(m));

  Settlement? get _settlement {
    if (_fields.values.any((c) => parseCop(c.text) == null)) {
      return null;
    }
    return Settlement(
      total: _total,
      transfer: _value(PaymentMethod.transfer),
      card: _value(PaymentMethod.card),
      cashTendered: _value(PaymentMethod.cash),
      breb: _value(PaymentMethod.breb),
    );
  }

  /// Mientras no toquen el efectivo, se propone lo que falta.
  void _suggestCash() {
    if (!_edited.contains(PaymentMethod.cash)) {
      _put(PaymentMethod.cash, _total - _nonCash);
    }
  }

  /// Tocar un medio le pone lo que falta por pagar. Tocar otro lo pasa para
  /// alla; si la persona ya habia escrito un valor, el pago se divide.
  void _select(PaymentMethod m) => setState(() {
    _active = m;
    _fresh = true;
    _error = null;
    final cash = _value(PaymentMethod.cash);
    final partialCash =
        _edited.contains(PaymentMethod.cash) && cash > 0 && cash < _total;
    if (!partialCash) {
      if (m != PaymentMethod.cash) {
        _edited.remove(PaymentMethod.cash);
      }
      for (final o in _others) {
        if (o != m && !_edited.contains(o)) {
          _put(o, 0);
        }
      }
    }
    if (m != PaymentMethod.cash && !_edited.contains(m)) {
      _put(m, 0);
      _put(m, _total - _nonCash - (partialCash ? cash : 0));
    }
    _suggestCash();
  });

  void _changed(PaymentMethod m) => setState(() {
    _active = m;
    _fresh = false;
    _error = null;
    _edited.add(m);
    _suggestCash();
  });

  void _type(String digits) {
    final field = _fields[_active]!;
    if (_fresh) {
      field.text = '0';
    }
    typeMoney(field, digits);
    _changed(_active);
  }

  void _erase() {
    eraseMoney(_fields[_active]!);
    _changed(_active);
  }

  /// Lo justo del medio escogido, contando lo que ya cubren los demas.
  void _exact() => setState(() {
    _error = null;
    _fresh = true;
    if (_active == PaymentMethod.cash) {
      _edited.remove(PaymentMethod.cash);
      _suggestCash();
      return;
    }
    final cash = _edited.contains(PaymentMethod.cash)
        ? _value(PaymentMethod.cash)
        : 0;
    final rest = _nonCash - _value(_active);
    _edited.add(_active);
    _put(_active, _total - rest - (cash < _total ? cash : 0));
    _suggestCash();
  });

  void _bill(int value) {
    _put(PaymentMethod.cash, value);
    _changed(PaymentMethod.cash);
    _fresh = true;
  }

  void _done(Settlement s) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Cobrado. Vueltas: ${formatCop(s.change)}')),
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _pay() async {
    final s = _settlement;
    if (s == null || s.problem != null || _busy) {
      return;
    }
    if (s.breb > 0) {
      await _waitBreb(s);
      return;
    }
    setState(() => _busy = true);
    final unsent = widget.order.lines.where((l) => !l.sent).toList();
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(orderRepositoryProvider);
    final printer = ref.read(printServiceProvider);
    try {
      await repo.pay(
        staff: widget.staff,
        orderId: widget.order.id,
        transfer: s.transfer,
        card: s.card,
        cashTendered: s.cashTendered,
      );
      printInBackground(messenger, () async {
        final paid = await repo.get(widget.order.id);
        return [
          if (unsent.isNotEmpty)
            ...await printer.printBatch(paid, unsent.first.batch),
          ...await printer.printReceipt(paid, cashTendered: s.cashTendered),
        ];
      });
      if (mounted) {
        _done(s);
      }
    } on OrderException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  /// Bre-B espera el SMS del banco antes de cobrar (RF-014-02).
  Future<void> _waitBreb(Settlement s) async {
    final wait = ref
        .read(brebWaiterProvider.notifier)
        .start(
          staff: widget.staff,
          order: widget.order,
          amount: s.breb,
          transfer: s.transfer,
          card: s.card,
          cashTendered: s.cashTendered,
        );
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => BrebWaitScreen(waitId: wait.id)),
    );
    if ((paid ?? false) && mounted) {
      _done(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasBreb = ref.watch(brebConfigProvider).value != null;
    final methods = [
      PaymentMethod.cash,
      PaymentMethod.transfer,
      if (hasBreb) PaymentMethod.breb,
      PaymentMethod.card,
    ];
    final s = _settlement;
    final order = widget.order;
    final name = order.kind == OrderKind.table
        ? 'mesa ${order.tableLabel}'
        : order.number;
    return CarticaScaffold(
      title: isWide(context) ? 'Cobrar $name' : 'Cobrar ${formatCop(_total)}',
      subtitle: order.kind == OrderKind.table ? order.number : null,
      child: LayoutBuilder(
        builder: (context, size) => size.maxWidth >= wideBreakpoint
            ? _wide(size.maxHeight, methods, s)
            : _narrow(size.maxHeight, methods, s),
      ),
    );
  }

  Widget _wide(double height, List<PaymentMethod> methods, Settlement? s) {
    final c = CarticaColors.of(context);
    // Pantallas bajas (1024 x 600): teclas mas cortas antes que recortar.
    final keyHeight = ((height - 300) / 4).clamp(50.0, 72.0);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1400, maxHeight: 760),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(28, 20, 16, 20),
                children: [
                  Text(
                    'Total a cobrar',
                    style: TextStyle(fontSize: 16, color: c.muted),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MoneyText(
                      _total,
                      key: const Key('pay-total'),
                      size: height < 560 ? 40 : 56,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '¿Cómo paga?',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                  for (final m in methods)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _method(m),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    'Para dividir el pago, escribe cuánto va en cada medio.',
                    style: TextStyle(fontSize: 14, color: c.muted),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 28, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _shortcuts(s),
                            const SizedBox(height: 12),
                            MoneyKeypad(
                              keyHeight: keyHeight,
                              onDigits: _type,
                              onErase: _erase,
                            ),
                          ],
                        ),
                      ),
                    ),
                    _confirm(s),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _narrow(double height, List<PaymentMethod> methods, Settlement? s) {
    final c = CarticaColors.of(context);
    final keyHeight = ((height - 380) / 4).clamp(48.0, 64.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (var i = 0; i < methods.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(child: _method(methods[i], compact: true)),
                      Expanded(
                        child: i + 1 < methods.length
                            ? _method(methods[i + 1], compact: true)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              _shortcuts(s),
              const SizedBox(height: 8),
              MoneyKeypad(
                keyHeight: keyHeight,
                gap: 8,
                onDigits: _type,
                onErase: _erase,
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.line)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: _confirm(s),
        ),
      ],
    );
  }

  static const _icons = {
    PaymentMethod.cash: Icons.payments_outlined,
    PaymentMethod.transfer: Icons.swap_horiz,
    PaymentMethod.breb: Icons.qr_code_2,
    PaymentMethod.card: Icons.credit_card,
  };

  Widget _method(PaymentMethod m, {bool compact = false}) {
    final c = CarticaColors.of(context);
    final active = m == _active;
    final ink = active ? c.brandText : c.ink;
    final used = active || _value(m) > 0;
    final label = Text(
      m.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: compact ? 14 : 17,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    );
    final field = TextField(
      key: Key('pay-${m.name}'),
      controller: _fields[m],
      focusNode: _focus[m],
      // El teclado ya esta en pantalla; el del PC tambien escribe aqui.
      keyboardType: TextInputType.none,
      inputFormatters: [CopInputFormatter()],
      onChanged: (_) => _changed(m),
      onTap: () {
        if (_active != m) {
          _select(m);
        }
      },
      onSubmitted: (_) => _pay(),
      textAlign: compact ? TextAlign.left : TextAlign.right,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: used ? ink : c.muted,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        filled: false,
        isDense: true,
        prefixText: r'$ ',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: compact
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(vertical: 18),
      ),
    );
    return Semantics(
      selected: active,
      child: Material(
        color: active ? c.brandTint : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: active ? c.brand : c.line,
            width: active ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('method-${m.name}'),
          onTap: () => _select(m),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 18,
              vertical: compact ? 8 : 2,
            ),
            child: Row(
              children: [
                Icon(_icons[m], color: ink),
                SizedBox(width: compact ? 10 : 14),
                if (compact)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [label, field],
                    ),
                  )
                else ...[
                  label,
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: IntrinsicWidth(child: field),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcuts(Settlement? s) {
    final cash = _active == PaymentMethod.cash;
    final due = _total - _nonCash;
    final tendered = _value(PaymentMethod.cash);
    final bills = cash ? cashShortcuts(due) : const <int>[];
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: _Shortcut(
            key: const Key('pay-exact'),
            label: 'Exacto',
            selected: cash && tendered == due,
            onPressed: _exact,
          ),
        ),
        for (final value in bills)
          Expanded(
            child: _Shortcut(
              key: Key('pay-bill-$value'),
              label: formatCop(value),
              selected: tendered == value,
              onPressed: () => _bill(value),
            ),
          ),
      ],
    );
  }

  Widget _confirm(Settlement? s) {
    final c = CarticaColors.of(context);
    final problem =
        _error ??
        (s == null ? 'Escribe valores en pesos, sin decimales.' : s.problem);
    final prints = (ref.watch(printersProvider).value ?? const []).any(
      (p) => p.tickets,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (problem != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              problem,
              key: const Key('pay-error'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: c.brandText,
              ),
            ),
          )
        else
          Row(
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vueltas',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    if (s!.nonCash > 0 || s.change > 0)
                      Text(
                        'Efectivo de la venta ${formatCop(s.cash)}',
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: MoneyText(
                    s.change,
                    key: const Key('pay-change'),
                    size: 40,
                    color: s.change > 0 ? c.ok : c.muted,
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 6),
        FilledButton(
          key: const Key('pay-confirm'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
          onPressed: s == null || s.problem != null || _busy ? null : _pay,
          child: Text(
            s != null && s.breb > 0
                ? 'Cobrar por Bre-B'
                : prints
                ? 'Cobrar e imprimir'
                : 'Cobrar',
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.label,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PillButton(
    label: label,
    selected: selected,
    dense: true,
    onPressed: onPressed,
  );
}
