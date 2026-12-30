import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/menu/menu_repository.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/printing/print_service.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import 'item_dialog.dart';
import 'menu_screen.dart';
import 'order_screens.dart';
import 'pay_screen.dart';
import 'print_feedback.dart';
import 'theme/cartica_theme.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/order_lines.dart';
import 'widgets/order_tile.dart';
import 'widgets/product_picker.dart';

/// Lo que se le puede hacer a un pedido abierto. Lo comparten la pantalla
/// del pedido y, en el celular, la lista que se abre aparte.
mixin _OrderActions<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Staff get staff;
  String get orderId;

  void _toast(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  OrderRepository get _repo => ref.read(orderRepositoryProvider);

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      ref.invalidate(orderProvider(orderId));
      if (done != null && mounted) {
        _toast(done);
      }
    } on OrderException catch (e) {
      if (mounted) {
        _toast(e.message);
      }
    }
  }

  Future<void> _add(MenuProduct product) async {
    if (product.modifierGroups.isEmpty) {
      await _run(
        () => _repo.addItem(staff: staff, orderId: orderId, product: product),
      );
      return;
    }
    final choice = await showDialog<ItemChoice>(
      context: context,
      builder: (_) => ItemDialog(product: product),
    );
    if (choice == null || !mounted) {
      return;
    }
    await _run(
      () => _repo.addItem(
        staff: staff,
        orderId: orderId,
        product: product,
        quantity: choice.quantity,
        optionIds: choice.optionIds,
        note: choice.note,
      ),
    );
  }

  Future<void> _remove(OrderLine line) async {
    String? reason;
    if (line.sent) {
      reason = await askText(
        context,
        title: 'Anular ${line.name}',
        label: 'Motivo',
      );
      if (reason == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    await _run(
      () => _repo.removeItem(staff: staff, itemId: line.id, reason: reason),
    );
  }

  /// Envia la tanda y la imprime aparte; la impresora no frena la venta.
  Future<void> _sendAndPrint() async {
    final messenger = ScaffoldMessenger.of(context);
    final batch = await _repo.send(staff: staff, orderId: orderId);
    if (batch == null) {
      return;
    }
    final printer = ref.read(printServiceProvider);
    final repo = _repo;
    printInBackground(
      messenger,
      () async => printer.printBatch(await repo.get(orderId), batch),
    );
  }

  /// Pedir la cuenta desde la caja: queda marcada y sale la precuenta
  /// (RF-012-05).
  Future<void> _requestBill() async {
    final messenger = ScaffoldMessenger.of(context);
    final view = await _repo.requestBill(staff: staff, orderId: orderId);
    final printer = ref.read(printServiceProvider);
    printInBackground(messenger, () => printer.printPreBill(view));
  }

  /// Pasar el pedido a otra mesa libre (RF-012-07).
  Future<void> _move() async {
    final table = await askText(
      context,
      title: 'Cambiar de mesa',
      label: 'Mesa nueva',
    );
    if (table == null || !mounted) {
      return;
    }
    await _run(
      () => _repo.moveTable(staff: staff, orderId: orderId, tableLabel: table),
      done: 'Pedido pasado a la mesa ${table.trim()}',
    );
  }

  /// Vuelve a sacar las tandas ya enviadas, marcadas como COPIA (RF-005-07).
  void _reprint(OrderView view) {
    final printer = ref.read(printServiceProvider);
    final batches = {
      for (final l in view.lines)
        if (l.sent) l.batch,
    };
    printInBackground(ScaffoldMessenger.of(context), () async {
      final failures = <PrintFailure>[];
      for (final batch in batches) {
        failures.addAll(await printer.printBatch(view, batch, copy: true));
      }
      return failures;
    });
  }

  Future<void> _void() async {
    final reason = await askText(
      context,
      title: 'Anular pedido',
      label: 'Motivo',
    );
    if (reason == null || !mounted) {
      return;
    }
    try {
      await _repo.voidOrder(staff: staff, orderId: orderId, reason: reason);
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on OrderException catch (e) {
      if (mounted) {
        _toast(e.message);
      }
    }
  }

  Future<void> _discount() async {
    final value = await askText(
      context,
      title: 'Descuento en porcentaje',
      label: 'Porcentaje (1 a 100)',
    );
    if (value == null || !mounted) {
      return;
    }
    final percent = int.tryParse(value.trim());
    final reason = await askText(context, title: 'Descuento', label: 'Motivo');
    if (reason == null || !mounted) {
      return;
    }
    await _run(
      () => _repo.applyDiscount(
        staff: staff,
        orderId: orderId,
        kind: DiscountKind.percent,
        value: percent ?? 0,
        reason: reason,
      ),
    );
  }

  Future<void> _pay(OrderView view) async {
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PayScreen(staff: staff, order: view),
      ),
    );
    if ((paid ?? false) && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _send() => _run(_sendAndPrint, done: 'Enviado a cocina');

  /// Lista, acciones y total del pedido.
  Widget _cart(OrderView view) => _Cart(
    view: view,
    isOwner: staff.role == 'owner',
    onRemove: _remove,
    onMove: _move,
    onVoid: _void,
    onDiscount: _discount,
    onBill: () => _run(_requestBill, done: 'Cuenta pedida'),
    onReprint: () => _reprint(view),
    onSend: _send,
    onPay: () => _pay(view),
  );
}

/// Armar el pedido: carta a un lado y lo que lleva al otro (HU-003-01,
/// HU-003-02, HU-018-02). En el celular la lista se abre desde abajo.
class OrderScreen extends ConsumerStatefulWidget {
  const OrderScreen({required this.staff, required this.orderId, super.key});

  final Staff staff;
  final String orderId;

  @override
  ConsumerState<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends ConsumerState<OrderScreen>
    with _OrderActions<OrderScreen> {
  @override
  Staff get staff => widget.staff;

  @override
  String get orderId => widget.orderId;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final view = ref.watch(orderProvider(orderId)).value;
    final menu = ref.watch(menuProvider).value;
    final products = menu == null
        ? const Center(child: CircularProgressIndicator())
        : ProductPicker(menu: menu, units: unitsByProduct(view), onAdd: _add);
    return CarticaScaffold(
      title: view == null
          ? 'Pedido'
          : isWide(context)
          ? _title(view)
          : view.title,
      subtitle: view == null
          ? null
          : 'hace ${elapsedLabel(view.createdAt, ref.watch(clockProvider)())}',
      child: LayoutBuilder(
        builder: (context, size) => size.maxWidth >= wideBreakpoint
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: products),
                  Container(
                    width: size.maxWidth >= 1000 ? 390 : 350,
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(left: BorderSide(color: c.line)),
                    ),
                    child: view == null
                        ? const Center(child: CircularProgressIndicator())
                        : _cart(view),
                  ),
                ],
              )
            : Column(
                children: [
                  Expanded(child: products),
                  if (view != null) _bottomBar(view),
                ],
              ),
      ),
    );
  }

  Widget _bottomBar(OrderView view) {
    final c = CarticaColors.of(context);
    final units = view.lines.fold(0, (sum, l) => sum + l.quantity);
    final unsent = unsentUnits(view);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('order-open-cart'),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(
                      'Ver pedido ($units)',
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            _CartScreen(staff: staff, orderId: orderId),
                      ),
                    ),
                  ),
                ),
              ),
              MoneyText(view.total, key: const Key('order-total'), size: 20),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _SendButton(unsent: unsent, short: true, onSend: _send),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('order-pay'),
                  onPressed: view.lines.isEmpty ? null : () => _pay(view),
                  child: const Text('Cobrar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _title(OrderView view) => view.title.contains(view.number)
    ? view.title
    : '${view.title} · ${view.number}';

/// El pedido completo en el celular.
class _CartScreen extends ConsumerStatefulWidget {
  const _CartScreen({required this.staff, required this.orderId});

  final Staff staff;
  final String orderId;

  @override
  ConsumerState<_CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<_CartScreen>
    with _OrderActions<_CartScreen> {
  @override
  Staff get staff => widget.staff;

  @override
  String get orderId => widget.orderId;

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(orderProvider(orderId)).value;
    return CarticaScaffold(
      title: view == null
          ? 'Pedido'
          : isWide(context)
          ? _title(view)
          : view.title,
      child: view == null
          ? const Center(child: CircularProgressIndicator())
          : ColoredBox(
              color: CarticaColors.of(context).surface,
              child: _cart(view),
            ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.unsent,
    required this.onSend,
    this.short = false,
  });

  final int unsent;
  final VoidCallback onSend;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return FilledButton(
      key: const Key('order-send'),
      style: FilledButton.styleFrom(
        backgroundColor: c.brandTint,
        foregroundColor: c.brandText,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: unsent == 0 ? null : onSend,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(short && unsent > 0 ? 'Enviar $unsent' : sendLabel(unsent)),
      ),
    );
  }
}

class _Cart extends StatelessWidget {
  const _Cart({
    required this.view,
    required this.isOwner,
    required this.onRemove,
    required this.onMove,
    required this.onVoid,
    required this.onDiscount,
    required this.onBill,
    required this.onReprint,
    required this.onSend,
    required this.onPay,
  });

  final OrderView view;
  final bool isOwner;
  final void Function(OrderLine line) onRemove;
  final VoidCallback onMove;
  final VoidCallback onVoid;
  final VoidCallback onDiscount;
  final VoidCallback onBill;
  final VoidCallback onReprint;
  final VoidCallback onSend;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final table = view.kind == OrderKind.table;
    final hasSent = view.lines.any((l) => l.sent);
    final extra = [
      if (isOwner)
        _SmallAction(
          key: const Key('order-discount'),
          label: 'Descuento',
          onPressed: onDiscount,
        ),
      if (table)
        _SmallAction(
          key: const Key('order-bill'),
          label: view.billRequested ? 'Repetir cuenta' : 'Pedir cuenta',
          onPressed: view.lines.isEmpty ? null : onBill,
        ),
      if (hasSent)
        _SmallAction(
          key: const Key('order-reprint'),
          label: 'Repetir comanda',
          onPressed: onReprint,
        ),
    ];
    final meta = [
      if (view.createdByName != null) 'Tomó: ${view.createdByName}',
      if (view.billRequested) 'Cuenta pedida',
    ].join(' · ');
    Widget amount(String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(text, style: TextStyle(fontSize: 14, color: c.muted)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  meta.isEmpty ? 'Pedido' : meta,
                  key: const Key('order-meta'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: view.billRequested ? c.warnInk : c.muted,
                  ),
                ),
              ),
              if (table)
                TextButton(
                  key: const Key('order-move'),
                  style: TextButton.styleFrom(foregroundColor: c.muted),
                  onPressed: onMove,
                  child: const Text('Cambiar mesa'),
                ),
              TextButton(
                key: const Key('order-void'),
                onPressed: onVoid,
                child: const Text('Anular'),
              ),
            ],
          ),
        ),
        Expanded(
          child: OrderLines(order: view, onRemove: onRemove),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (extra.isNotEmpty)
                Row(
                  spacing: 8,
                  children: [for (final e in extra) Expanded(child: e)],
                ),
              if (view.discount > 0)
                amount('Descuento: -${formatCop(view.discount)}'),
              if (view.deliveryFee > 0)
                amount('Domicilio: ${formatCop(view.deliveryFee)}'),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: MoneyText(
                        view.total,
                        key: const Key('order-total'),
                        size: 30,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _SendButton(unsent: unsentUnits(view), onSend: onSend),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('order-pay'),
                style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
                onPressed: view.lines.isEmpty ? null : onPay,
                child: Text(
                  view.lines.isEmpty
                      ? 'Cobrar'
                      : 'Cobrar ${formatCop(view.total)}',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      style: const TextStyle(fontSize: 14),
    ),
  );
}
