import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/floor_models.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../money/cop.dart';
import 'floor_plan.dart';
import 'order_screen.dart';
import 'print_feedback.dart';
import 'theme/cartica_theme.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/keypad.dart';
import 'widgets/pill_button.dart';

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

/// Abre un pedido encima de la seccion. La lista se refresca sola al volver.
Future<void> openOrder(BuildContext context, Staff staff, String orderId) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderScreen(staff: staff, orderId: orderId),
      ),
    );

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
    final c = CarticaColors.of(context);
    return CarticaScaffold(
      title: 'Nuevo pedido',
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        key: const Key('order-kind'),
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final k in OrderKind.values)
                            PillButton(
                              label: k.label,
                              selected: k == _kind,
                              onPressed: () => setState(() {
                                _kind = k;
                                _error = null;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      if (_kind == OrderKind.table) ...[
                        _TablePlan(onTable: _fromPlan),
                        TextField(
                          key: const Key('table-label'),
                          controller: _table,
                          decoration: const InputDecoration(
                            labelText: 'Número o nombre de la mesa',
                          ),
                          onSubmitted: (_) => _create(),
                        ),
                      ],
                      if (_kind == OrderKind.delivery)
                        Column(
                          spacing: 12,
                          children: [
                            TextField(
                              key: const Key('customer-name'),
                              controller: _name,
                              decoration: const InputDecoration(
                                labelText: 'Nombre',
                              ),
                            ),
                            TextField(
                              key: const Key('customer-phone'),
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Teléfono',
                              ),
                            ),
                            TextField(
                              key: const Key('customer-address'),
                              controller: _address,
                              decoration: const InputDecoration(
                                labelText: 'Dirección',
                              ),
                            ),
                            TextField(
                              key: const Key('delivery-fee'),
                              controller: _fee,
                              keyboardType: TextInputType.number,
                              inputFormatters: [CopInputFormatter()],
                              decoration: const InputDecoration(
                                labelText: 'Valor del domicilio',
                                prefixText: r'$ ',
                              ),
                            ),
                          ],
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            key: const Key('order-error'),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: c.brandText,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: FilledButton(
                  key: const Key('order-create'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 60),
                  ),
                  onPressed: _create,
                  child: const Text('Crear pedido'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
          SizedBox(
            height: isWide(context) ? 320 : null,
            child: FloorPlanView(
              areas: floor,
              orders: orders,
              now: ref.watch(clockProvider)(),
              grid: !isWide(context),
              onTable: onTable,
            ),
          ),
          const SizedBox(height: 8),
          const Text('O escribe la mesa:'),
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
