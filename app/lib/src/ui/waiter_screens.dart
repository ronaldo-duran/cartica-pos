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
import '../money/cop.dart';
import 'breb_screens.dart';
import 'floor_plan.dart';
import 'item_dialog.dart';
import 'menu_screen.dart';
import 'order_screens.dart' show askText;

void _toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

String _lanMessage(Object error) => switch (error) {
  LanUnavailable() => 'Sin conexion con la caja. No se envio nada.',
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Celular de mesero')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'En la caja principal, abre "Caja principal" y toca '
            '"Emparejar un celular". Escribe aqui la direccion y el codigo '
            'que aparecen. El celular debe estar en el wifi del local.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('waiter-host'),
            controller: _host,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Direccion de la caja',
              hintText: '192.168.1.20',
            ),
          ),
          TextField(
            key: const Key('waiter-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'Codigo'),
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
          if (_error != null)
            Text(
              _error!,
              key: const Key('waiter-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('waiter-pair'),
            onPressed: _busy ? null : _pair,
            child: Text(_busy ? 'Emparejando...' : 'Emparejar'),
          ),
        ],
      ),
    );
  }
}

/// El celular del mesero: PIN y luego las mesas (spec 012).
class WaiterGate extends ConsumerStatefulWidget {
  const WaiterGate({required this.link, super.key});

  final WaiterLink link;

  @override
  ConsumerState<WaiterGate> createState() => _WaiterGateState();
}

class _WaiterGateState extends ConsumerState<WaiterGate> {
  final _pin = TextEditingController();
  WaiterSession? _session;
  String? _error;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(smsReaderProvider.notifier).restore());
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final client = ref.read(lanClientProvider);
      final session = await client.signIn(widget.link, _pin.text);
      await syncWaiterMenu(ref, widget.link, session);
      _pin.clear();
      setState(() => _session = session);
    } on LanRejected catch (e) {
      if (e.deviceRevoked) {
        await ref.read(sessionProvider.notifier).unpairWaiter();
        return;
      }
      setState(() => _error = e.message);
    } on LanUnavailable catch (e) {
      setState(() => _error = _lanMessage(e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.link.merchantName)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Mesero · ${widget.link.registerName}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('waiter-pin'),
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'PIN',
                  errorText: _error,
                ),
                onSubmitted: (_) => _signIn(),
              ),
              FilledButton(
                key: const Key('waiter-signin'),
                onPressed: _busy ? null : _signIn,
                child: Text(_busy ? 'Entrando...' : 'Entrar'),
              ),
              const SizedBox(height: 24),
              TextButton(
                key: const Key('waiter-unpair'),
                onPressed: () =>
                    ref.read(sessionProvider.notifier).unpairWaiter(),
                child: const Text('Desemparejar este celular'),
              ),
              const SmsReaderSwitch(forwarding: true),
            ],
          ),
        ),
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
    return Scaffold(
      appBar: AppBar(
        title: Text('Mesas · ${widget.session.name}'),
        actions: [
          IconButton(
            key: const Key('waiter-signout'),
            tooltip: 'Salir',
            icon: const Icon(Icons.logout),
            onPressed: widget.onSignOut,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_offline)
            Card(
              key: const Key('waiter-offline'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Sin conexion con la caja. Revisa el wifi o que la caja '
                  'principal tenga la app abierta.',
                ),
              ),
            ),
          if (floor.isNotEmpty)
            FloorPlanView(
              areas: floor,
              orders: _orders,
              now: ref.watch(clockProvider)(),
              onTable: (table, _) => _open(table.name),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in _orders)
                ActionChip(
                  key: Key('waiter-order-${o.tableLabel}'),
                  label: Text(
                    'Mesa ${o.tableLabel} · ${formatCop(o.total)}'
                    '${o.billRequested ? ' · cuenta' : ''}',
                  ),
                  onPressed: () => _open(o.tableLabel ?? ''),
                ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('waiter-table'),
                  controller: _table,
                  decoration: const InputDecoration(labelText: 'Mesa'),
                  onSubmitted: _open,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('waiter-open'),
                onPressed: () => _open(_table.text),
                child: const Text('Abrir'),
              ),
            ],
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
    if (table == null) {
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
    final menu = ref.watch(menuProvider).value ?? const <MenuCategory>[];
    final unsent = order.lines.where((l) => !l.sent).length;
    return Scaffold(
      appBar: AppBar(title: Text('Mesa ${order.tableLabel} · ${order.number}')),
      body: ListView(
        key: const Key('waiter-order'),
        padding: const EdgeInsets.all(8),
        children: [
          if (order.createdByName != null || order.billRequested)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                [
                  if (order.createdByName != null)
                    'Tomo: ${order.createdByName}',
                  if (order.billRequested) 'Cuenta pedida',
                ].join(' · '),
              ),
            ),
          for (final line in order.lines)
            ListTile(
              key: Key('waiter-line-${line.id}'),
              dense: true,
              title: Text('${line.quantity} x ${line.name}'),
              subtitle: Text(
                [
                  ...line.modifiers.map((m) => m.name),
                  if (line.note != null) line.note!,
                  if (line.sent) 'En cocina' else 'Sin enviar',
                ].join(' · '),
              ),
              trailing: line.sent
                  ? Text(formatCop(line.total))
                  : IconButton(
                      key: Key('waiter-remove-${line.id}'),
                      tooltip: 'Quitar',
                      icon: const Icon(Icons.close),
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => _client.removeItem(
                                widget.link,
                                widget.session,
                                orderId: order.id,
                                itemId: line.id,
                              ),
                            ),
                    ),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Total ${formatCop(order.total)}',
              key: const Key('waiter-total'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const Divider(),
          for (final category in menu) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
              child: Text(
                category.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final p in category.products)
              ListTile(
                key: Key('waiter-add-${p.id}'),
                enabled: !p.isSoldOut && !_busy,
                title: Text(p.name),
                trailing: Text(p.isSoldOut ? 'Agotado' : formatCop(p.price)),
                onTap: () => _add(p),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('waiter-send'),
                  onPressed: unsent == 0 || _busy
                      ? null
                      : () => _run(
                          () => _client.send(
                            widget.link,
                            widget.session,
                            order.id,
                          ),
                          done: 'Enviado a cocina',
                        ),
                  child: Text(unsent == 0 ? 'Enviar' : 'Enviar ($unsent)'),
                ),
              ),
              const SizedBox(width: 8),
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
                  child: const Text('Cuenta'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: const Key('waiter-move'),
                  onPressed: _busy || order.kind != OrderKind.table
                      ? null
                      : _move,
                  child: const Text('Mesa'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
