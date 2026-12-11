import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/database.dart';
import '../breb/breb_waiter.dart';
import '../breb/sms_parser.dart';
import '../printing/print_service.dart';
import '../session/providers.dart';
import 'device_registry.dart';
import 'lan_api.dart';
import 'lan_client.dart';
import 'lan_protocol.dart';
import 'lan_server.dart';
import 'waiter_link_store.dart';

/// Como esta la caja principal (spec 011).
class PrincipalState {
  const PrincipalState({
    this.running = false,
    this.addresses = const [],
    this.code,
    this.devices = const [],
    this.connected = 0,
    this.failures = const [],
    this.error,
  });

  final bool running;
  final List<String> addresses;
  final PairingCode? code;
  final List<PairedDevice> devices;
  final int connected;

  /// Comandas o precuentas que no salieron (RF-011-07).
  final List<PrintFailure> failures;
  final String? error;

  PrincipalState copyWith({
    bool? running,
    List<String>? addresses,
    PairingCode? Function()? code,
    List<PairedDevice>? devices,
    int? connected,
    List<PrintFailure>? failures,
    String? Function()? error,
  }) => PrincipalState(
    running: running ?? this.running,
    addresses: addresses ?? this.addresses,
    code: code == null ? this.code : code(),
    devices: devices ?? this.devices,
    connected: connected ?? this.connected,
    failures: failures ?? this.failures,
    error: error == null ? this.error : error(),
  );
}

final deviceRegistryProvider = Provider<DeviceRegistry>(
  (ref) => DeviceRegistry(
    ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Direcciones de la caja en la red; las pruebas la sobreescriben.
final localAddressesProvider = Provider<Future<List<String>> Function()>(
  (ref) => localAddresses,
);

/// Puerto de la caja principal; las pruebas usan 0 (cualquiera libre).
final lanPortProvider = Provider<int>((ref) => lanPort);

final waiterLinkStoreProvider = Provider<WaiterLinkStore>(
  (ref) => SecureWaiterLinkStore(),
);

final lanClientProvider = Provider<LanClient>(
  (ref) => LanClient(ref.watch(httpClientProvider)),
);

final principalProvider = NotifierProvider<PrincipalController, PrincipalState>(
  PrincipalController.new,
);

/// Enciende y apaga el servidor del local y lleva el emparejamiento. El
/// ajuste queda guardado: al abrir la app la caja vuelve a ser principal.
class PrincipalController extends Notifier<PrincipalState> {
  static const settingKey = 'lan_principal';

  LanServer? _server;
  LanApi? _api;

  @override
  PrincipalState build() {
    ref.onDispose(() => unawaited(_server?.stop()));
    return const PrincipalState();
  }

  DeviceRegistry get _registry => ref.read(deviceRegistryProvider);

  /// Si el dueno la dejo como principal, la vuelve a encender.
  Future<void> restore() async {
    final on = await ref.read(localStoreProvider).readSetting(settingKey);
    if (on == '1' && !state.running) {
      await start();
    }
  }

  Future<void> start() async {
    final print = ref.read(printServiceProvider);
    final api = _api ??= LanApi(
      registry: _registry,
      orders: ref.read(orderRepositoryProvider),
      menu: ref.read(menuRepositoryProvider),
      store: ref.read(localStoreProvider),
      clock: ref.read(clockProvider),
      onSent: (order, batch) =>
          unawaited(print.printBatch(order, batch).then(_failed)),
      onBillRequested: (order) =>
          unawaited(print.printPreBill(order).then(_failed)),
      onSms: receiveSms,
    );
    final server = _server ??= LanServer(api);
    try {
      await server.start(port: ref.read(lanPortProvider));
    } on Object catch (e) {
      state = state.copyWith(
        error: () => 'No se pudo abrir el puerto $lanPort: $e',
      );
      return;
    }
    await ref.read(localStoreProvider).writeSetting(settingKey, '1');
    state = state.copyWith(
      running: true,
      addresses: await ref.read(localAddressesProvider)(),
      error: () => null,
    );
    await refresh();
  }

  Future<void> stop() async {
    await _server?.stop();
    _registry.cancelPairing();
    await ref.read(localStoreProvider).writeSetting(settingKey, '0');
    state = state.copyWith(running: false, code: () => null);
  }

  int? get port => _server?.port;

  void newCode(String staffId) {
    state = state.copyWith(
      code: () => _registry.startPairing(staffId: staffId),
    );
  }

  Future<void> remove(String deviceId) async {
    await _registry.remove(deviceId);
    _api?.forget(deviceId);
    await refresh();
  }

  Future<void> refresh() async {
    state = state.copyWith(
      code: () => _registry.currentCode,
      devices: await _registry.list(),
      connected: _registry.connected(),
    );
  }

  Future<void> retry() async {
    final again = <PrintFailure>[];
    for (final f in state.failures) {
      again.addAll(await f.retry());
    }
    state = state.copyWith(failures: again);
  }

  /// Un SMS que paso un celular emparejado (RF-014-05, RF-014-06).
  Future<bool> receiveSms(BrebSms sms) async {
    final config = await ref.read(menuRepositoryProvider).brebConfig();
    if (config == null || !BrebSmsParser(config).senderAllowed(sms.sender)) {
      return false;
    }
    return await ref.read(brebWaiterProvider.notifier).receive(sms) != null;
  }

  void dismissFailures() => state = state.copyWith(failures: const []);

  void _failed(List<PrintFailure> failures) {
    if (failures.isNotEmpty && ref.mounted) {
      state = state.copyWith(failures: [...state.failures, ...failures]);
    }
  }
}
