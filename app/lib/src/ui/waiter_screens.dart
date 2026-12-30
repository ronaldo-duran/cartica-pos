import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/floor_models.dart';
import '../data/api/menu_models.dart';
import '../features/breb/sms_reader.dart';
import '../features/lan/lan_client.dart';
import '../features/lan/lan_protocol.dart';
import '../features/lan/principal_controller.dart';
import '../features/menu/menu_repository.dart';
import '../features/orders/order_math.dart';
import '../features/orders/order_repository.dart';
import '../features/session/providers.dart';
import '../features/session/session_controller.dart';
import 'breb_screens.dart';
import 'floor_plan.dart';
import 'item_dialog.dart';
import 'menu_screen.dart';
import 'order_screens.dart' show askText;
import 'theme/cartica_theme.dart';
import 'widgets/brand_split.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/form_body.dart';
import 'widgets/order_lines.dart';
import 'widgets/order_tile.dart';
import 'widgets/pin_pad.dart';
import 'widgets/product_picker.dart';

void _toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

String _lanMessage(Object error) => switch (error) {
  LanUnavailable() => 'Sin conexión con la caja. No se envió nada.',
  LanRejected(:final message) => message,
  _ => '$error',
};

/// Emparejar este celular con la caja principal (RF-011-02, RF-012-02).
class WaiterPairScreen extends ConsumerStatefulWidget {
  const WaiterPairScreen({super.key});

  @override
  ConsumerState<WaiterPairScreen> createState() => _WaiterPairState();
}

class _WaiterPairState extends ConsumerState<WaiterPairScreen> {
  final _host = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_host, _code, _name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pair() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final link = await ref
          .read(lanClientProvider)
          .pair(host: _host.text, code: _code.text, name: _name.text);
      await ref.read(sessionProvider.notifier).pairWaiter(link);
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on Object catch (e) {
      setState(() => _error = _lanMessage(e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => CarticaScaffold(
    title: 'Celular de mesero',
    showConnection: false,
    child: FormBody(
      maxWidth: 480,
      children: [
        Text(
          'En la caja, abre Turno, "Caja principal y meseros" y toca '
          '"Emparejar un celular". Escribe aquí la dirección y el código '
          'que aparecen. El celular debe estar en el wifi del local.',
          style: TextStyle(fontSize: 16, color: CarticaColors.of(context).ink),
        ),
        TextField(
          key: const Key('waiter-host'),
          controller: _host,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Dirección de la caja',
            hintText: '192.168.1.20',
          ),
        ),
        TextField(
          key: const Key('waiter-code'),
          controller: _code,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'Código'),
        ),
        TextField(
          key: const Key('waiter-name'),
          controller: _name,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Nombre de este celular',
            hintText: 'Celular de Luis',
          ),
        ),
        if (_error != null) ErrorText(_error!, key: const Key('waiter-error')),
        FilledButton(
          key: const Key('waiter-pair'),
          style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
          onPressed: _busy ? null : _pair,
          child: Text(_busy ? 'Emparejando...' : 'Emparejar'),
        ),
      ],
    ),
  );
}

/// El celular del mesero: PIN y luego las mesas (spec 012).
class WaiterGate extends ConsumerStatefulWidget {
  const WaiterGate({required this.link, super.key});

  final WaiterLink link;

  @override
  ConsumerState<WaiterGate> createState() => _WaiterGateState();
}

class _WaiterGateState extends ConsumerState<WaiterGate> {
  WaiterSession? _session;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(smsReaderProvider.notifier).restore());
  }

  Future<bool> _signIn(String pin) async {
    try {
      final client = ref.read(lanClientProvider);
      final session = await client.signIn(widget.link, pin);
      await syncWaiterMenu(ref, widget.link, session);
      if (mounted) {
        setState(() {
          _session = session;
          _error = null;
        });
      }
    } on LanRejected catch (e) {
      if (e.deviceRevoked) {
        await ref.read(sessionProvider.notifier).unpairWaiter();
        return false;
      }
      if (mounted) {
        setState(() => _error = e.message);
      }
      return true;
    } on LanUnavailable catch (e) {
      if (mounted) {
        setState(() => _error = _lanMessage(e));
      }
    }
    return false;
  }

  /// La caja dijo que la sesion o el equipo ya no sirven.
  Future<void> _lost(LanRejected e) async {
    if (e.deviceRevoked) {
      await ref.read(sessionProvider.notifier).unpairWaiter();
      return;
    }
    if (mounted) {
      setState(() {
        _session = null;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session != null) {
      return WaiterHome(
        link: widget.link,
        session: session,
        onLost: _lost,
        onSignOut: () => setState(() => _session = null),
      );
    }
    return BrandSplit(
      title: widget.link.merchantName,
      subtitle: 'Mesero · ${widget.link.registerName}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          PinPad(message: _error, onSubmit: _signIn),
          TextButton(
            key: const Key('waiter-unpair'),
            onPressed: () => ref.read(sessionProvider.notifier).unpairWaiter(),
            child: const Text('Desemparejar este celular'),
          ),
          const SmsReaderSwitch(forwarding: true),
        ],
      ),
    );
  }
}

/// Baja la carta y el plano de la caja principal a este celular.
Future<void> syncWaiterMenu(
  WidgetRef ref,
  WaiterLink link,
  WaiterSession session,
) async {
  final json = await ref.read(lanClientProvider).menu(link, session);
  await ref.read(menuRepositoryProvider).apply(MenuDto.fromJson(json));
  ref
    ..invalidate(floorProvider)
    ..invalidate(menuProvider);
}

/// Mesas del local con su estado, al dia cada 2 segundos (RNF-012-02).
class WaiterHome extends ConsumerStatefulWidget {
  const WaiterHome({
    required this.link,
    required this.session,
    required this.onLost,
    required this.onSignOut,
    super.key,
  });

  static const pollEvery = Duration(seconds: 2);

  final WaiterLink link;
  final WaiterSession session;
  final Future<void> Function(LanRejected error) onLost;
  final VoidCallback onSignOut;

  @override
  ConsumerState<WaiterHome> createState() => _WaiterHomeState();
}

class _WaiterHomeState extends ConsumerState<WaiterHome> {
  final _table = TextEditingController();
  List<OrderView> _orders = const [];
  var _offline = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_poll());
    _timer = Timer.periodic(WaiterHome.pollEvery, (_) => unawaited(_poll()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _table.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    try {
      final state = await ref
          .read(lanClientProvider)
          .state(widget.link, widget.session);
      if (state.menuVersion !=
          await ref.read(menuRepositoryProvider).version()) {
        await syncWaiterMenu(ref, widget.link, widget.session);
      }
      if (mounted) {
        setState(() {
          _orders = state.orders;
          _offline = false;
        });
      }
    } on LanUnavailable {
      if (mounted) {
        setState(() => _offline = true);
      }
    } on LanRejected catch (e) {
      if (e.deviceRevoked || e.sessionExpired) {
        await widget.onLost(e);
      }
    }
  }

  Future<void> _open(String table) async {
    if (table.trim().isEmpty) {
      return;
    }
    try {
      final order = await ref
          .read(lanClientProvider)
          .openTable(widget.link, widget.session, table);
      if (!mounted) {
        return;
      }
      _table.clear();
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WaiterOrderScreen(
            link: widget.link,
            session: widget.session,
            initial: order,
            onLost: widget.onLost,
          ),
        ),
      );
      await _poll();
    } on LanRejected catch (e) {
      if (e.deviceRevoked || e.sessionExpired) {
        await widget.onLost(e);
      } else if (mounted) {
        _toast(context, e.message);
      }
    } on LanUnavailable catch (e) {
      if (mounted) {
        setState(() => _offline = true);
        _toast(context, _lanMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final floor = ref.watch(floorProvider).value ?? const <FloorArea>[];
    final now = ref.watch(clockProvider)();
    final c = CarticaColors.of(context);
    return CarticaScaffold(
      title: 'Mesas · ${widget.session.name}',
      showConnection: false,
      actions: [
        IconButton(
          key: const Key('waiter-signout'),
          tooltip: 'Salir',
          icon: const Icon(Icons.logout),
          onPressed: widget.onSignOut,
        ),
      ],
      banners: [
        if (_offline)
          const StatusNotice(
            key: Key('waiter-offline'),
            icon: Icons.wifi_off_outlined,
            title: 'Sin conexión con la caja',
            body:
                'Revisa el wifi o que la caja principal tenga la app abierta.',
          ),
      ],
      child: FormBody(
        maxWidth: 1100,
        children: [
          if (floor.isNotEmpty)
            FloorPlanView(
              areas: floor,
              orders: _orders,
              now: now,
              grid: !isWide(context),
              onTable: (table, _) => _open(table.name),
            ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('waiter-table'),
                  controller: _table,
                  decoration: InputDecoration(
                    labelText: floor.isEmpty ? 'Mesa' : 'Otra mesa',
                  ),
                  onSubmitted: _open,
                ),
              ),
              FilledButton(
                key: const Key('waiter-open'),
                onPressed: () => _open(_table.text),
                child: const Text('Abrir'),
              ),
            ],
          ),
          if (_orders.isNotEmpty)
            Text(
              'Pedidos abiertos',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
          for (final o in sortOpenOrders(_orders))
            OrderTile(
              key: Key('waiter-order-${o.tableLabel}'),
              order: o,
              now: now,
              onTap: () => _open(o.tableLabel ?? ''),
            ),
        ],
      ),
    );
  }
}

/// Pedido de una mesa en el celular (RF-012-03 a RF-012-07). Todo lo que se
/// ve es lo que la caja principal confirmo (RF-012-08).
class WaiterOrderScreen extends ConsumerStatefulWidget {
  const WaiterOrderScreen({
    required this.link,
    required this.session,
    required this.initial,
    required this.onLost,
    super.key,
  });

  final WaiterLink link;
  final WaiterSession session;
  final OrderView initial;
  final Future<void> Function(LanRejected error) onLost;

  @override
  ConsumerState<WaiterOrderScreen> createState() => _WaiterOrderState();
}

class _WaiterOrderState extends ConsumerState<WaiterOrderScreen> {
  late OrderView _order = widget.initial;
  var _busy = false;

  /// En pantalla angosta: la lista del pedido en vez de la carta.
  var _showLines = false;

  LanClient get _client => ref.read(lanClientProvider);

  Future<void> _run(Future<OrderView> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      final order = await action();
      if (!mounted) {
        return;
      }
      setState(() => _order = order);
      if (done != null) {
        _toast(context, done);
      }
    } on LanRejected catch (e) {
      if (e.deviceRevoked || e.sessionExpired) {
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
        await widget.onLost(e);
      } else if (mounted) {
        _toast(context, e.message);
      }
    } on LanUnavailable catch (e) {
      if (mounted) {
        _toast(context, _lanMessage(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _add(MenuProduct product) async {
    var choice = const ItemChoice(1, [], '');
    if (product.modifierGroups.isNotEmpty) {
      final picked = await showDialog<ItemChoice>(
        context: context,
        builder: (_) => ItemDialog(product: product),
      );
      if (picked == null) {
        return;
      }
      choice = picked;
    }
    await _run(
      () => _client.addItem(
        widget.link,
        widget.session,
        orderId: _order.id,
        productId: product.id,
        quantity: choice.quantity,
        optionIds: choice.optionIds,
        note: choice.note,
      ),
    );
  }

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
      () => _client.moveTable(widget.link, widget.session, _order.id, table),
      done: 'Pedido pasado a la mesa ${table.trim()}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final c = CarticaColors.of(context);
    final products = ProductPicker(
      menu: ref.watch(menuProvider).value ?? const <MenuCategory>[],
      units: unitsByProduct(order),
      keyPrefix: 'waiter-add-',
      enabled: !_busy,
      onAdd: _add,
    );
    return LayoutBuilder(
      builder: (context, size) {
        final wide = size.maxWidth >= wideBreakpoint;
        final showLines = !wide && _showLines;
        return PopScope(
          // Volver desde la lista regresa a la carta, no a las mesas.
          canPop: !showLines,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) {
              setState(() => _showLines = false);
            }
          },
          child: CarticaScaffold(
            key: const Key('waiter-order'),
            title: 'Mesa ${order.tableLabel} · ${order.number}',
            subtitle: _meta.isEmpty ? null : _meta,
            toastLift: wide ? 0 : 210,
            showConnection: false,
            child: wide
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
                        child: Column(
                          children: [
                            Expanded(child: _lines()),
                            _bar(wide),
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Expanded(
                        child: showLines
                            ? ColoredBox(color: c.surface, child: _lines())
                            : products,
                      ),
                      _bar(wide),
                    ],
                  ),
          ),
        );
      },
    );
  }

  String get _meta => [
    if (_order.createdByName != null) 'Tomó: ${_order.createdByName}',
    if (_order.billRequested) 'Cuenta pedida',
  ].join(' · ');

  Widget _lines() => OrderLines(
    order: _order,
    canRemoveSent: false,
    keyPrefix: 'waiter-',
    onRemove: _busy
        ? null
        : (line) => _run(
            () => _client.removeItem(
              widget.link,
              widget.session,
              orderId: _order.id,
              itemId: line.id,
            ),
          ),
  );

  /// Cuantos productos lleva, el total y lo que se puede hacer.
  Widget _bar(bool wide) {
    final order = _order;
    final c = CarticaColors.of(context);
    final units = order.lines.fold(0, (sum, l) => sum + l.quantity);
    final unsent = unsentUnits(order);
    final count = Text(
      units == 1 ? 'Lleva 1 producto' : 'Lleva $units productos',
      overflow: TextOverflow.ellipsis,
    );
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (!wide && order.billRequested)
            Text(
              _meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.warnInk,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: wide
                      ? count
                      : TextButton.icon(
                          key: const Key('waiter-toggle-lines'),
                          icon: Icon(
                            _showLines
                                ? Icons.restaurant_menu
                                : Icons.receipt_long_outlined,
                          ),
                          label: _showLines
                              ? const Text('Ver la carta')
                              : count,
                          onPressed: () =>
                              setState(() => _showLines = !_showLines),
                        ),
                ),
              ),
              MoneyText(order.total, key: const Key('waiter-total'), size: 22),
            ],
          ),
          FilledButton(
            key: const Key('waiter-send'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
            onPressed: unsent == 0 || _busy
                ? null
                : () => _run(
                    () => _client.send(widget.link, widget.session, order.id),
                    done: 'Enviado a cocina',
                  ),
            child: Text(sendLabel(unsent)),
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('waiter-bill'),
                  onPressed: order.lines.isEmpty || _busy
                      ? null
                      : () => _run(
                          () => _client.requestBill(
                            widget.link,
                            widget.session,
                            order.id,
                          ),
                          done: 'Cuenta pedida a la caja',
                        ),
                  child: const FittedBox(child: Text('Pedir cuenta')),
                ),
              ),
              Expanded(
                child: OutlinedButton(
                  key: const Key('waiter-move'),
                  onPressed: _busy || order.kind != OrderKind.table
                      ? null
                      : _move,
                  child: const FittedBox(child: Text('Cambiar mesa')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
