import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api/breb_models.dart';
import '../lan/lan_client.dart';
import '../lan/lan_protocol.dart';
import '../lan/principal_controller.dart';
import '../session/providers.dart';
import '../session/session_controller.dart';
import 'breb_waiter.dart';
import 'sms_inbox.dart';
import 'sms_parser.dart';

class SmsReaderState {
  const SmsReaderState({
    this.supported = false,
    this.enabled = false,
    this.pending = 0,
    this.error,
  });

  final bool supported;
  final bool enabled;

  /// SMS de pago que el celular aun no le pudo pasar a la caja.
  final int pending;
  final String? error;

  SmsReaderState copyWith({
    bool? supported,
    bool? enabled,
    int? pending,
    String? Function()? error,
  }) => SmsReaderState(
    supported: supported ?? this.supported,
    enabled: enabled ?? this.enabled,
    pending: pending ?? this.pending,
    error: error == null ? this.error : error(),
  );
}

final smsReaderProvider = NotifierProvider<SmsReader, SmsReaderState>(
  SmsReader.new,
);

/// Lee los SMS del banco en este equipo (RF-014-05). En la caja confirma
/// los cobros que esperan; en un celular emparejado se los pasa a la caja
/// principal. Solo sale del equipo lo de RNF-014-01.
class SmsReader extends Notifier<SmsReaderState> {
  static const settingKey = 'sms_reader';
  static const retryEvery = Duration(seconds: 5);

  StreamSubscription<RawSms>? _subscription;
  Timer? _retry;
  final _pending = <BrebSms>[];
  BrebConfig? _remoteConfig;

  @override
  SmsReaderState build() {
    ref.onDispose(_stop);
    return SmsReaderState(supported: ref.read(smsInboxProvider).supported);
  }

  /// Si el dueno la dejo encendida y el permiso sigue, vuelve a escuchar.
  Future<void> restore() async {
    final inbox = ref.read(smsInboxProvider);
    final on = await ref.read(localStoreProvider).readSetting(settingKey);
    if (on == '1' && inbox.supported && await inbox.granted()) {
      _listen();
    }
  }

  /// Pide el permiso de SMS solo ahora, cuando el dueno la activa.
  Future<bool> enable() async {
    final inbox = ref.read(smsInboxProvider);
    if (!inbox.supported) {
      state = state.copyWith(
        error: () => 'Este equipo no recibe SMS. Usa un celular Android.',
      );
      return false;
    }
    if (!await inbox.request()) {
      state = state.copyWith(
        error: () => 'Sin el permiso de SMS no se pueden confirmar pagos.',
      );
      return false;
    }
    await ref.read(localStoreProvider).writeSetting(settingKey, '1');
    _listen();
    return true;
  }

  Future<void> disable() async {
    await ref.read(localStoreProvider).writeSetting(settingKey, '0');
    _stop();
    state = state.copyWith(enabled: false, pending: 0, error: () => null);
  }

  /// Un SMS que llego; publico para las pruebas.
  Future<void> handle(RawSms raw) async {
    final session = ref.read(sessionProvider).value;
    if (session is WaiterPaired) {
      await _forward(session.link, raw);
      return;
    }
    final config = await ref.read(menuRepositoryProvider).brebConfig();
    if (config == null) {
      return;
    }
    final sms = BrebSmsParser(config)
        .parse(sender: raw.sender, body: raw.body, receivedAt: raw.receivedAt);
    if (sms != null) {
      await ref.read(brebWaiterProvider.notifier).receive(sms);
    }
  }

  void _listen() {
    _subscription ??= ref
        .read(smsInboxProvider)
        .messages
        .listen((raw) => unawaited(handle(raw)));
    state = state.copyWith(enabled: true, error: () => null);
  }

  void _stop() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _retry?.cancel();
    _retry = null;
    _pending.clear();
    _remoteConfig = null;
  }

  Future<void> _forward(WaiterLink link, RawSms raw) async {
    final client = ref.read(lanClientProvider);
    try {
      _remoteConfig ??= await client.brebConfig(link);
    } on LanUnavailable {
      state = state.copyWith(error: () => 'La caja no responde.');
      return;
    } on LanRejected catch (e) {
      state = state.copyWith(error: () => e.message);
      return;
    }
    final config = _remoteConfig;
    if (config == null) {
      return;
    }
    final sms = BrebSmsParser(config)
        .parse(sender: raw.sender, body: raw.body, receivedAt: raw.receivedAt);
    if (sms == null) {
      return;
    }
    _pending.add(sms);
    await flush(link);
  }

  /// Pasa a la caja los SMS pendientes; si no responde, vuelve a intentar
  /// cada pocos segundos (la caja compara con la hora del SMS, no con la
  /// de llegada).
  Future<void> flush(WaiterLink link) async {
    final client = ref.read(lanClientProvider);
    while (_pending.isNotEmpty) {
      try {
        await client.forwardSms(link, _pending.first);
        _pending.removeAt(0);
      } on LanUnavailable {
        _retry ??= Timer.periodic(retryEvery, (_) => unawaited(flush(link)));
        state = state.copyWith(
          pending: _pending.length,
          error: () => 'La caja no responde; se reintenta solo.',
        );
        return;
      } on LanRejected catch (e) {
        _pending.removeAt(0);
        state = state.copyWith(error: () => e.message);
      }
    }
    _retry?.cancel();
    _retry = null;
    if (ref.mounted) {
      state = state.copyWith(pending: 0, error: () => null);
    }
  }
}
