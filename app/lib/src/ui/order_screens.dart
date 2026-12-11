import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/floor_models.dart';
import '../features/breb/breb_waiter.dart';
import '../features/menu/menu_repository.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/printing/print_service.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import 'breb_screens.dart';
import 'floor_plan.dart';
import 'menu_screen.dart';
import 'print_feedback.dart';
import 'sync_status_bar.dart';

final openOrdersProvider = FutureProvider.autoDispose<List<OrderView>>(
  (ref) => ref.watch(orderRepositoryProvider).openOrders(),
);

final orderProvider = FutureProvider.autoDispose.family<OrderView, String>(
  (ref, id) => ref.watch(orderRepositoryProvider).get(id),
);

void _toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Pide un texto (motivo) en un dialogo. Null si se cancela.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        key: const Key('ask-text'),
        controller: controller,
        autofocus: true,
        maxLength: 120,
        decoration: InputDecoration(labelText: label),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('ask-ok'),
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: const Text('Aceptar'),
        ),
      ],
    ),
  );
}

/// Mesas y pedidos abiertos con su total (RF-003-06).
class OpenOrdersList extends ConsumerWidget {
  const OpenOrdersList({required this.staff, super.key});

  final Staff staff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(openOrdersProvider);
    return switch (orders) {
      AsyncData(:final value) when value.isEmpty => const Text(
        'No hay pedidos abiertos.',
      ),
      AsyncData(:final value) => Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final order in value)
            ActionChip(
              key: Key('open-order-${order.number}'),
              avatar: Icon(
                order.kind == OrderKind.table
                    ? Icons.table_restaurant
                    : Icons.receipt_long,
              ),
              label: Text(
                '${order.title} · ${formatCop(order.total)}'
                '${order.billRequested ? ' · cuenta pedida' : ''}',
              ),
              onPressed: () => openOrder(context, ref, staff, order.id),
            ),
        ],
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

Future<void> openOrder(
  BuildContext context,
  WidgetRef ref,
  Staff staff,
  String orderId,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrderScreen(staff: staff, orderId: orderId),
    ),
  );
  ref.invalidate(openOrdersProvider);
}

/// Tipo de pedido y datos del domicilio (RF-003-01, RF-003-08).
class NewOrderScreen extends ConsumerStatefulWidget {
  const NewOrderScreen({
    required this.staff,
    this.initialKind = OrderKind.counter,
    super.key,
  });

  final Staff staff;
  final OrderKind initialKind;

  @override
  ConsumerState<NewOrderScreen> createState() => _NewOrderState();
}

class _NewOrderState extends ConsumerState<NewOrderScreen> {
  late var _kind = widget.initialKind;
  final _table = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _fee = TextEditingController(text: '0');
  String? _error;

  @override
  void dispose() {
    for (final c in [_table, _name, _phone, _address, _fee]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Tocar una mesa del plano: la libre se abre, la ocupada se sigue
  /// (RF-017-05).
  Future<void> _fromPlan(FloorTable table, OrderView? order) async {
    if (order == null) {
      _table.text = table.name;
      await _create();
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(staff: widget.staff, orderId: order.id),
      ),
    );
  }

  Future<void> _create() async {
    final fee = _kind == OrderKind.delivery ? parseCop(_fee.text) : 0;
    if (fee == null) {
      setState(() => _error = 'Escribe el valor del domicilio en pesos.');
      return;
    }
    try {
      final order = await ref
          .read(orderRepositoryProvider)
          .create(
            staff: widget.staff,
            kind: _kind,
            tableLabel: _table.text,
            customerName: _name.text,
            customerPhone: _phone.text,
            customerAddress: _address.text,
            deliveryFee: fee,
          );
      if (!mounted) {
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OrderScreen(staff: widget.staff, orderId: order.id),
        ),
      );
    } on OrderException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      appBar: AppBar(title: const Text('Nuevo pedido')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<OrderKind>(
            key: const Key('order-kind'),
            segments: [
              for (final k in OrderKind.values)
                ButtonSegment(value: k, label: Text(k.label)),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 12),
          if (_kind == OrderKind.table) ...[
            _TablePlan(onTable: _fromPlan),
            TextField(
              key: const Key('table-label'),
              controller: _table,
              decoration: const InputDecoration(labelText: 'Mesa'),
            ),
          ],
          if (_kind == OrderKind.delivery) ...[
            TextField(
              key: const Key('customer-name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            TextField(
              key: const Key('customer-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Telefono'),
            ),
            TextField(
              key: const Key('customer-address'),
              controller: _address,
              decoration: const InputDecoration(labelText: 'Direccion'),
            ),
            TextField(
              key: const Key('delivery-fee'),
              controller: _fee,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Valor del domicilio',
                prefixText: r'$ ',
              ),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                key: const Key('order-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('order-create'),
            onPressed: _create,
            child: const Text('Crear pedido'),
          ),
        ],
      ),
    );
  }
}

/// Armar el pedido: carta, items y acciones (HU-003-01, HU-003-02).
final _planOrdersProvider = FutureProvider.autoDispose<List<OrderView>>(
  (ref) => ref.watch(orderRepositoryProvider).openOrders(),
);

/// El plano si el comercio lo dibujo; si no, nada y queda escribir la mesa
/// (RF-017-06).
class _TablePlan extends ConsumerWidget {
  const _TablePlan({required this.onTable});

  final void Function(FloorTable table, OrderView? order) onTable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final floor = ref.watch(floorProvider).value ?? const [];
    // Su propio proveedor: la lista del inicio se refresca al volver a ella
    // y no debe quedar fija con lo que se vio aqui.
    final orders = ref.watch(_planOrdersProvider).value;
    if (floor.isEmpty || orders == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FloorPlanView(
            areas: floor,
            orders: orders,
            now: ref.watch(clockProvider)(),
            onTable: onTable,
          ),
          const SizedBox(height: 8),
          const Text('O escribe la mesa:'),
        ],
      ),
    );
  }
}

class OrderScreen extends ConsumerWidget {
  const OrderScreen({required this.staff, required this.orderId, super.key});

  final Staff staff;
  final String orderId;

  OrderRepository _repo(WidgetRef ref) => ref.read(orderRepositoryProvider);

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action, {
    String? done,
  }) async {
    try {
      await action();
      ref.invalidate(orderProvider(orderId));
      if (done != null && context.mounted) {
        _toast(context, done);
      }
    } on OrderException catch (e) {
      if (context.mounted) {
        _toast(context, e.message);
      }
    }
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    MenuProduct product,
  ) async {
    if (product.modifierGroups.isEmpty) {
      await _run(
        context,
        ref,
        () =>
            _repo(ref)
                .addItem(staff: staff, orderId: orderId, product: product),
      );
      return;
    }
    final choice = await showDialog<ItemChoice>(
      context: context,
      builder: (_) => ItemDialog(product: product),
    );
    if (choice == null || !context.mounted) {
      return;
    }
    await _run(
      context,
      ref,
      () => _repo(ref).addItem(
        staff: staff,
        orderId: orderId,
        product: product,
        quantity: choice.quantity,
        optionIds: choice.optionIds,
        note: choice.note,
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    OrderLine line,
  ) async {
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
    if (!context.mounted) {
      return;
    }
    await _run(
      context,
      ref,
      () =>
          _repo(ref).removeItem(staff: staff, itemId: line.id, reason: reason),
    );
  }

  /// Envia la tanda y la imprime aparte; la impresora no frena la venta.
  Future<void> _sendAndPrint(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final batch = await _repo(ref).send(staff: staff, orderId: orderId);
    if (batch == null) {
      return;
    }
    final printer = ref.read(printServiceProvider);
    final repo = _repo(ref);
    printInBackground(
      messenger,
      () async => printer.printBatch(await repo.get(orderId), batch),
    );
  }

  /// Pedir la cuenta desde la caja: queda marcada y sale la precuenta
  /// (RF-012-05).
  Future<void> _requestBill(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final view = await _repo(ref).requestBill(staff: staff, orderId: orderId);
    final printer = ref.read(printServiceProvider);
    printInBackground(messenger, () => printer.printPreBill(view));
  }

  /// Pasar el pedido a otra mesa libre (RF-012-07).
  Future<void> _move(BuildContext context, WidgetRef ref) async {
    final table = await askText(
      context,
      title: 'Cambiar de mesa',
      label: 'Mesa nueva',
    );
    if (table == null || !context.mounted) {
      return;
    }
    await _run(
      context,
      ref,
      () =>
          _repo(ref)
              .moveTable(staff: staff, orderId: orderId, tableLabel: table),
      done: 'Pedido pasado a la mesa ${table.trim()}',
    );
  }

  /// Vuelve a sacar las tandas ya enviadas, marcadas como COPIA (RF-005-07).
  void _reprint(BuildContext context, WidgetRef ref, OrderView view) {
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

  Future<void> _void(BuildContext context, WidgetRef ref) async {
    final reason = await askText(
      context,
      title: 'Anular pedido',
      label: 'Motivo',
    );
    if (reason == null || !context.mounted) {
      return;
    }
    try {
      await _repo(ref)
          .voidOrder(staff: staff, orderId: orderId, reason: reason);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } on OrderException catch (e) {
      if (context.mounted) {
        _toast(context, e.message);
      }
    }
  }

  Future<void> _discount(BuildContext context, WidgetRef ref) async {
    final value = await askText(
      context,
      title: 'Descuento en porcentaje',
      label: 'Porcentaje (1 a 100)',
    );
    if (value == null || !context.mounted) {
      return;
    }
    final percent = int.tryParse(value.trim());
    final reason = await askText(context, title: 'Descuento', label: 'Motivo');
    if (reason == null || !context.mounted) {
      return;
    }
    await _run(
      context,
      ref,
      () => _repo(ref).applyDiscount(
        staff: staff,
        orderId: orderId,
        kind: DiscountKind.percent,
        value: percent ?? 0,
        reason: reason,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderProvider(orderId));
    final menu = ref.watch(menuProvider);
    final view = order.value;

    final products = switch (menu) {
      AsyncData(:final value) => ListView(
        key: const Key('order-menu'),
        padding: const EdgeInsets.all(8),
        children: [
          for (final category in value) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                category.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in category.products)
                  ElevatedButton(
                    key: Key('add-${p.id}'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(96, 56),
                    ),
                    onPressed: p.isSoldOut ? null : () => _add(context, ref, p),
                    child: Text(
                      '${p.name}\n${p.isSoldOut ? 'Agotado' : formatCop(p.price)}',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };

    final cart = view == null
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Expanded(
                child: view.lines.isEmpty
                    ? const Center(
                        child: Text('Toca un producto para agregarlo.'),
                      )
                    : ListView(
                        key: const Key('order-lines'),
                        children: [
                          for (final line in view.lines)
                            ListTile(
                              key: Key('line-${line.id}'),
                              title: Text('${line.quantity} x ${line.name}'),
                              subtitle: Text(
                                [
                                  ...line.modifiers.map((m) => m.name),
                                  if (line.note != null) line.note!,
                                  if (line.sent) 'En cocina',
                                ].join(' · '),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(formatCop(line.total)),
                                  IconButton(
                                    key: Key('remove-${line.id}'),
                                    tooltip: line.sent ? 'Anular' : 'Quitar',
                                    icon: const Icon(Icons.close),
                                    onPressed: () =>
                                        _remove(context, ref, line),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              if (view.billRequested || view.createdByName != null)
                Text(
                  [
                    if (view.createdByName != null)
                      'Tomo: ${view.createdByName}',
                    if (view.billRequested) 'Cuenta pedida',
                  ].join(' · '),
                  key: const Key('order-meta'),
                ),
              if (view.discount > 0)
                Text('Descuento: -${formatCop(view.discount)}'),
              if (view.deliveryFee > 0)
                Text('Domicilio: ${formatCop(view.deliveryFee)}'),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  'Total ${formatCop(view.total)}',
                  key: const Key('order-total'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(
                    key: const Key('order-send'),
                    onPressed: view.hasUnsent
                        ? () => _run(
                            context,
                            ref,
                            () => _sendAndPrint(context, ref),
                            done: 'Enviado a cocina',
                          )
                        : null,
                    child: const Text('Enviar a cocina'),
                  ),
                  if (view.lines.any((l) => l.sent))
                    OutlinedButton(
                      key: const Key('order-reprint'),
                      onPressed: () => _reprint(context, ref, view),
                      child: const Text('Reimprimir comanda'),
                    ),
                  if (staff.role == 'owner')
                    OutlinedButton(
                      key: const Key('order-discount'),
                      onPressed: () => _discount(context, ref),
                      child: const Text('Descuento'),
                    ),
                  OutlinedButton(
                    key: const Key('order-void'),
                    onPressed: () => _void(context, ref),
                    child: const Text('Anular'),
                  ),
                  FilledButton(
                    key: const Key('order-pay'),
                    onPressed: view.lines.isEmpty
                        ? null
                        : () async {
                            final paid = await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) =>
                                    PayScreen(staff: staff, order: view),
                              ),
                            );
                            if (paid == true && context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                    child: const Text('Cobrar'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          );

    return Scaffold(
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      appBar: AppBar(
        title: Text(view == null ? 'Pedido' : '${view.title} · ${view.number}'),
        actions: [
          if (view != null && view.kind == OrderKind.table) ...[
            IconButton(
              key: const Key('order-bill'),
              tooltip: view.billRequested
                  ? 'Reimprimir cuenta'
                  : 'Pedir cuenta',
              icon: const Icon(Icons.request_quote),
              onPressed: view.lines.isEmpty
                  ? null
                  : () => _run(
                      context,
                      ref,
                      () => _requestBill(context, ref),
                      done: 'Cuenta pedida',
                    ),
            ),
            IconButton(
              key: const Key('order-move'),
              tooltip: 'Cambiar mesa',
              icon: const Icon(Icons.swap_horiz),
              onPressed: () => _move(context, ref),
            ),
          ],
        ],
      ),
      body: LayoutBuilder(
        builder: (context, size) => size.maxWidth >= 700
            ? Row(
                children: [
                  Expanded(flex: 3, child: products),
                  const VerticalDivider(width: 1),
                  Expanded(flex: 2, child: cart),
                ],
              )
            : Column(
                children: [
                  Expanded(child: products),
                  const Divider(height: 1),
                  Expanded(child: cart),
                ],
              ),
      ),
    );
  }
}

/// Cantidad, adicionales y nota que eligio quien toma el pedido.
class ItemChoice {
  const ItemChoice(this.quantity, this.optionIds, this.note);

  final int quantity;
  final List<String> optionIds;
  final String note;
}

/// Dialogo para agregar un producto con adicionales (RF-003-02). Lo usan la
/// caja y el celular del mesero.
class ItemDialog extends StatefulWidget {
  const ItemDialog({required this.product, super.key});

  final MenuProduct product;

  @override
  State<ItemDialog> createState() => ItemDialogState();
}

class ItemDialogState extends State<ItemDialog> {
  var _quantity = 1;
  final _selected = <String>{};
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _accept() {
    final ids = [
      for (final g in widget.product.modifierGroups)
        for (final o in g.options)
          if (_selected.contains(o.id)) o.id,
    ];
    try {
      OrderRepository.validateModifiers(widget.product, ids);
    } on OrderException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    Navigator.of(context).pop(ItemChoice(_quantity, ids, _note.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product.name),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  key: const Key('qty-minus'),
                  icon: const Icon(Icons.remove),
                  onPressed: _quantity > 1
                      ? () => setState(() => _quantity--)
                      : null,
                ),
                Text('$_quantity', key: const Key('qty')),
                IconButton(
                  key: const Key('qty-plus'),
                  icon: const Icon(Icons.add),
                  onPressed: _quantity < 99
                      ? () => setState(() => _quantity++)
                      : null,
                ),
              ],
            ),
            for (final group in widget.product.modifierGroups) ...[
              Text(
                '${group.name} (${group.minChoices} a ${group.maxChoices})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final option in group.options)
                CheckboxListTile(
                  key: Key('option-${option.id}'),
                  value: _selected.contains(option.id),
                  title: Text(
                    option.price > 0
                        ? '${option.name} +${formatCop(option.price)}'
                        : option.name,
                  ),
                  onChanged: (on) => setState(
                    () => on == true
                        ? _selected.add(option.id)
                        : _selected.remove(option.id),
                  ),
                ),
            ],
            TextField(
              key: const Key('item-note'),
              controller: _note,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Nota'),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('item-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('item-add'),
          onPressed: _accept,
          child: const Text('Agregar'),
        ),
      ],
    );
  }
}

/// Cobro con uno o varios medios y vueltas (HU-003-03).
class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({required this.staff, required this.order, super.key});

  final Staff staff;
  final OrderView order;

  @override
  ConsumerState<PayScreen> createState() => _PayState();
}

class _PayState extends ConsumerState<PayScreen> {
  final _transfer = TextEditingController(text: '0');
  final _card = TextEditingController(text: '0');
  final _breb = TextEditingController(text: '0');
  late final _cash = TextEditingController(text: widget.order.total.toString());
  String? _error;

  @override
  void dispose() {
    for (final c in [_transfer, _card, _breb, _cash]) {
      c.dispose();
    }
    super.dispose();
  }

  Settlement? get _settlement {
    final transfer = parseCop(_transfer.text);
    final card = parseCop(_card.text);
    final cash = parseCop(_cash.text);
    final breb = parseCop(_breb.text);
    if (transfer == null || card == null || cash == null || breb == null) {
      return null;
    }
    return Settlement(
      total: widget.order.total,
      transfer: transfer,
      card: card,
      cashTendered: cash,
      breb: breb,
    );
  }

  Future<void> _pay() async {
    final s = _settlement;
    if (s == null) {
      setState(() => _error = 'Escribe valores en pesos, sin decimales.');
      return;
    }
    if (s.breb > 0) {
      await _waitBreb(s);
      return;
    }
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
        _toast(context, 'Cobrado. Vueltas: ${formatCop(s.change)}');
        Navigator.of(context).pop(true);
      }
    } on OrderException catch (e) {
      setState(() => _error = e.message);
    }
  }

  var _cashEdited = false;

  /// Mientras el cajero no toque el efectivo, se propone lo que falta.
  void _suggestCash(TextEditingController changed) {
    if (identical(changed, _cash)) {
      _cashEdited = true;
      return;
    }
    if (_cashEdited) {
      return;
    }
    final rest =
        widget.order.total -
        [
          _transfer,
          _card,
          _breb,
        ].fold<int>(0, (sum, c) => sum + (parseCop(c.text) ?? 0));
    _cash.text = (rest < 0 ? 0 : rest).toString();
  }

  /// Bre-B espera el SMS del banco antes de cobrar (RF-014-02).
  Future<void> _waitBreb(Settlement s) async {
    final problem = s.problem;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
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
      _toast(context, 'Cobrado. Vueltas: ${formatCop(s.change)}');
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _settlement;
    final breb = ref.watch(brebConfigProvider).value;
    Widget field(String key, String label, TextEditingController c) =>
        TextField(
          key: Key(key),
          controller: c,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() => _suggestCash(c)),
          decoration: InputDecoration(labelText: label, prefixText: r'$ '),
        );
    return Scaffold(
      appBar: AppBar(title: Text('Cobrar ${widget.order.number}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Total ${formatCop(widget.order.total)}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          field('pay-transfer', 'Transferencia', _transfer),
          field('pay-card', 'Datafono', _card),
          if (breb != null) field('pay-breb', 'Bre-B', _breb),
          field('pay-cash', 'Efectivo recibido', _cash),
          const SizedBox(height: 12),
          if (s != null && s.problem == null)
            Text(
              'Efectivo de la venta ${formatCop(s.cash)} · '
              'Vueltas ${formatCop(s.change)}',
              key: const Key('pay-change'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          if (s?.problem != null || _error != null)
            Text(
              _error ?? s!.problem!,
              key: const Key('pay-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('pay-confirm'),
            onPressed: _pay,
            child: const Text('Cobrar'),
          ),
        ],
      ),
    );
  }
}

final paidOrdersProvider = FutureProvider.autoDispose
    .family<List<OrderView>, String>(
      (ref, shiftId) => ref.watch(orderRepositoryProvider).paidInShift(shiftId),
    );

/// Pedidos cobrados del turno; el dueno puede anular uno (CA-006-02).
class PaidOrdersScreen extends ConsumerWidget {
  const PaidOrdersScreen({
    required this.staff,
    required this.shiftId,
    super.key,
  });

  final Staff staff;
  final String shiftId;

  /// Copia el ticket como texto para mandarlo por WhatsApp (RF-005-09).
  Future<void> _copy(
    BuildContext context,
    WidgetRef ref,
    OrderView order,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = await ref
        .read(printServiceProvider)
        .receiptText(order, cashTendered: order.cashTendered);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(
      const SnackBar(content: Text('Ticket copiado. Pegalo en WhatsApp.')),
    );
  }

  Future<void> _void(
    BuildContext context,
    WidgetRef ref,
    OrderView order,
  ) async {
    final reason = await askText(
      context,
      title: 'Anular ${order.number}',
      label: 'Motivo',
    );
    if (reason == null || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(orderRepositoryProvider)
          .voidOrder(staff: staff, orderId: order.id, reason: reason);
      ref.invalidate(paidOrdersProvider(shiftId));
    } on OrderException catch (e) {
      if (context.mounted) {
        _toast(context, e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(paidOrdersProvider(shiftId));
    return Scaffold(
      appBar: AppBar(title: const Text('Cobrados del turno')),
      body: switch (orders) {
        AsyncData(:final value) when value.isEmpty => const Center(
          child: Text('Aun no hay pedidos cobrados.'),
        ),
        AsyncData(:final value) => ListView(
          children: [
            for (final order in value)
              ListTile(
                key: Key('paid-${order.number}'),
                title: Text('${order.number} · ${order.title}'),
                subtitle: Text(formatCop(order.total)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('reprint-${order.number}'),
                      tooltip: 'Reimprimir ticket (COPIA)',
                      icon: const Icon(Icons.print),
                      onPressed: () => printInBackground(
                        ScaffoldMessenger.of(context),
                        () => ref
                            .read(printServiceProvider)
                            .printReceipt(
                              order,
                              cashTendered: order.cashTendered,
                              copy: true,
                            ),
                      ),
                    ),
                    IconButton(
                      key: Key('copy-${order.number}'),
                      tooltip: 'Copiar ticket',
                      icon: const Icon(Icons.copy),
                      onPressed: () => _copy(context, ref, order),
                    ),
                    if (staff.role == 'owner')
                      TextButton(
                        key: Key('void-${order.number}'),
                        onPressed: () => _void(context, ref, order),
                        child: const Text('Anular'),
                      ),
                  ],
                ),
              ),
          ],
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
