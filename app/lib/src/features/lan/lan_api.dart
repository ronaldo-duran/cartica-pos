import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../core/clock.dart';
import '../auth/pin_authenticator.dart';
import '../breb/sms_parser.dart';
import '../menu/menu_repository.dart';
import '../orders/order_math.dart';
import '../orders/order_repository.dart';
import '../session/local_store.dart';
import '../shift/shift_repository.dart';
import 'device_registry.dart';
import 'lan_protocol.dart';

/// Respuesta de la caja principal: estado HTTP y cuerpo JSON.
class LanResponse {
  const LanResponse(this.status, this.body);

  final int status;
  final Map<String, Object?> body;
}

class _Session {
  _Session(this.staff, this.deviceId, this.expiresAt);

  final Staff staff;
  final String deviceId;
  final DateTime expiresAt;
}

/// Lo que la caja principal le responde a los celulares (specs 011 y 012).
///
/// Los celulares no guardan pedidos: cada orden se aplica aqui con el
/// repositorio de pedidos de la caja y a nombre de quien la hizo, asi que
/// los eventos, la numeracion y la subida a la nube no cambian (ADR 0011).
/// Las escrituras van una detras de otra (RF-011-06).
class LanApi {
  LanApi({
    required this.registry,
    required this.orders,
    required this.menu,
    required this.store,
    required this.onSent,
    required this.onBillRequested,
    this.onSms,
    this.clock = systemClock,
    Random? random,
  }) : _random = random ?? Random.secure();

  static const sessionLifetime = Duration(hours: 12);

  final DeviceRegistry registry;
  final OrderRepository orders;
  final MenuRepository menu;
  final LocalStore store;
  final Clock clock;
  final Random _random;

  /// La tanda salio: la caja imprime la comanda de cada estacion
  /// (RF-011-05). No se espera a la impresora para responder.
  final void Function(OrderView order, int batch) onSent;

  /// Pidieron la cuenta: la caja imprime la precuenta (RF-012-05).
  final void Function(OrderView order) onBillRequested;

  /// Un celular paso un SMS de pago; true si confirmo un cobro (RF-014-05).
  final Future<bool> Function(BrebSms sms)? onSms;

  final _sessions = <String, _Session>{};
  Future<void> _queue = Future.value();

  Future<LanResponse> handle(
    String method,
    String path,
    Map<String, String> headers,
    Object? body,
  ) async {
    try {
      final json = body is Map<String, Object?> ? body : <String, Object?>{};
      if (method == 'POST' && path == '/v1/pair') {
        return await _pair(json);
      }
      final deviceId = headers[headerDevice];
      if (!await registry.verify(deviceId, headers[headerDeviceKey])) {
        return _error(
          401,
          'device_revoked',
          'Este celular ya no esta emparejado con la caja.',
        );
      }
      if (method == 'POST' && path == '/v1/session') {
        return await _signIn(deviceId!, json);
      }
      if (method == 'GET' && path == '/v1/breb') {
        final config = await menu.brebConfig();
        return LanResponse(200, {
          'breb': config == null
              ? null
              : {'senders': config.senders, 'phrase': config.phrase},
        });
      }
      if (method == 'POST' && path == '/v1/sms') {
        return await _sms(json);
      }
      final session = _session(headers[headerSession], deviceId!);
      if (session == null) {
        return _error(401, 'session_expired', 'Vuelve a entrar con tu PIN.');
      }
      final staff = session.staff;
      final parts = path.split('/').where((p) => p.isNotEmpty).toList();
      return switch ((method, parts)) {
        ('GET', ['v1', 'menu']) => LanResponse(200, await menu.snapshotJson()),
        ('GET', ['v1', 'state']) => LanResponse(200, await _state()),
        ('GET', ['v1', 'orders', final id]) => _order(await orders.get(id)),
        ('POST', ['v1', 'tables', 'open']) => await _serial(
          () async => _order(
            await orders.openTable(
              staff: staff,
              tableLabel: _text(json, 'table'),
            ),
          ),
        ),
        ('POST', ['v1', 'orders', final id, 'items']) => await _serial(
          () => _addItem(staff, id, json),
        ),
        ('POST', ['v1', 'orders', final id, 'items', final item, 'remove']) =>
          await _serial(() async {
            await orders.removeItem(
              staff: staff,
              itemId: item,
              reason: json['reason'] as String?,
            );
            return _order(await orders.get(id));
          }),
        ('POST', ['v1', 'orders', final id, 'send']) => await _serial(() async {
          final batch = await orders.send(staff: staff, orderId: id);
          final view = await orders.get(id);
          if (batch != null) {
            onSent(view, batch);
          }
          return _order(view);
        }),
        ('POST', ['v1', 'orders', final id, 'bill']) => await _serial(() async {
          final view = await orders.requestBill(staff: staff, orderId: id);
          onBillRequested(view);
          return _order(view);
        }),
        ('POST', ['v1', 'orders', final id, 'move']) => await _serial(
          () async => _order(
            await orders.moveTable(
              staff: staff,
              orderId: id,
              tableLabel: _text(json, 'table'),
            ),
          ),
        ),
        _ => _error(404, 'not_found', 'La caja no conoce esa peticion.'),
      };
    } on OrderException catch (e) {
      return _error(422, 'order', e.message);
    } on PairingFailed catch (e) {
      return _error(422, 'pairing', e.message);
    } on FormatException catch (e) {
      return _error(400, 'bad_request', e.message);
    }
  }

  /// Un SMS de pago que reenvia un celular emparejado. La caja vuelve a
  /// revisar el remitente con su propia lista (RF-014-06).
  Future<LanResponse> _sms(Map<String, Object?> json) async {
    final amount = json['amount'];
    final reference = json['reference_last4'];
    final receivedAt = DateTime.tryParse(_text(json, 'received_at'));
    if (amount is! int ||
        amount <= 0 ||
        receivedAt == null ||
        (reference != null && (reference is! String || reference.length > 4))) {
      throw const FormatException('SMS invalido.');
    }
    final sms = BrebSms(
      sender: BrebSmsParser.normalizeSender(_text(json, 'sender')),
      amount: amount,
      receivedAt: receivedAt.toUtc(),
      reference: reference as String?,
    );
    final matched = await _serial(
      () async => LanResponse(200, {
        'matched': await (onSms?.call(sms) ?? Future.value(false)),
      }),
    );
    return matched;
  }

  /// Cierra las sesiones de un equipo que el dueno quito.
  void forget(String deviceId) =>
      _sessions.removeWhere((_, s) => s.deviceId == deviceId);

  Future<LanResponse> _pair(Map<String, Object?> json) async {
    final credentials = await registry.pair(
      code: _text(json, 'code'),
      name: json['name'] is String ? json['name']! as String : '',
    );
    final info = await store.registerInfo();
    return LanResponse(201, {
      'device_id': credentials.deviceId,
      'key': credentials.key,
      'merchant_name': info?.merchantName ?? '',
      'register_name': info?.registerName ?? '',
    });
  }

  /// PIN con su propio conteo de errores por celular (RF-011-03).
  Future<LanResponse> _signIn(
    String deviceId,
    Map<String, Object?> json,
  ) async {
    final result = await PinAuthenticator(
      store,
      clock: clock,
      scope: deviceId,
    ).attempt(_text(json, 'pin'));
    switch (result) {
      case PinAccepted(:final staff):
        if (!canTakeOrders(staff.role)) {
          return _error(403, 'role', 'Tu rol no toma pedidos.');
        }
        final token = base64Url.encode(
          List<int>.generate(32, (_) => _random.nextInt(256)),
        );
        _sessions[token] = _Session(
          staff,
          deviceId,
          clock().add(sessionLifetime),
        );
        return LanResponse(200, {
          'session': token,
          'staff': {'id': staff.id, 'name': staff.name, 'role': staff.role},
        });
      case PinRejected(:final attemptsLeft):
        return _error(
          401,
          'pin_rejected',
          'PIN incorrecto. Quedan $attemptsLeft intentos.',
        );
      case PinLocked(:final until):
        return _error(
          423,
          'pin_locked',
          'Demasiados intentos. Espera hasta las '
              '${until.toLocal().hour.toString().padLeft(2, '0')}:'
              '${until.toLocal().minute.toString().padLeft(2, '0')}.',
        );
    }
  }

  _Session? _session(String? token, String deviceId) {
    final session = token == null ? null : _sessions[token];
    if (session == null ||
        session.deviceId != deviceId ||
        !session.expiresAt.isAfter(clock())) {
      if (token != null) {
        _sessions.remove(token);
      }
      return null;
    }
    return session;
  }

  Future<Map<String, Object?>> _state() async => {
    'menu_version': await menu.version(),
    'orders': [
      for (final o in await orders.openOrders())
        if (o.kind == OrderKind.table) o.toJson(),
    ],
  };

  Future<LanResponse> _addItem(
    Staff staff,
    String orderId,
    Map<String, Object?> json,
  ) async {
    final productId = _text(json, 'product_id');
    final product = [for (final c in await menu.load()) ...c.products]
        .where((p) => p.id == productId)
        .firstOrNull;
    if (product == null) {
      throw const OrderException('Ese producto ya no esta en la carta.');
    }
    await orders.addItem(
      staff: staff,
      orderId: orderId,
      product: product,
      quantity: json['quantity'] is int ? json['quantity']! as int : 1,
      optionIds: [
        for (final o in json['option_ids'] as List<Object?>? ?? const [])
          if (o is String) o,
      ],
      note: json['note'] as String?,
    );
    return _order(await orders.get(orderId));
  }

  Future<LanResponse> _serial(Future<LanResponse> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  static LanResponse _order(OrderView view) =>
      LanResponse(200, {'order': view.toJson()});

  static LanResponse _error(int status, String code, String message) =>
      LanResponse(status, {'error': code, 'message': message});

  static String _text(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Falta $key.');
    }
    return value;
  }
}
