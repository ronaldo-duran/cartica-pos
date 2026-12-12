import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../data/api/breb_models.dart';
import '../breb/sms_parser.dart';
import '../orders/order_repository.dart';
import 'lan_protocol.dart';

/// Lo que guarda el celular del mesero tras emparejarse (RF-012-02).
class WaiterLink {
  const WaiterLink({
    required this.host,
    required this.deviceId,
    required this.key,
    required this.merchantName,
    required this.registerName,
  });

  factory WaiterLink.fromJson(Map<String, Object?> json) => WaiterLink(
    host: json['host']! as String,
    deviceId: json['device_id']! as String,
    key: json['key']! as String,
    merchantName: json['merchant_name']! as String,
    registerName: json['register_name']! as String,
  );

  final String host;
  final String deviceId;
  final String key;
  final String merchantName;
  final String registerName;

  Map<String, Object?> toJson() => {
    'host': host,
    'device_id': deviceId,
    'key': key,
    'merchant_name': merchantName,
    'register_name': registerName,
  };
}

/// Mesero con sesion abierta en la caja principal.
class WaiterSession {
  const WaiterSession({
    required this.token,
    required this.staffId,
    required this.name,
    required this.role,
  });

  final String token;
  final String staffId;
  final String name;
  final String role;
}

/// Cliente del celular del mesero hacia la caja principal. Nada se da por
/// hecho si la caja no lo confirma (RF-012-08).
class LanClient {
  LanClient(this._http, {this.timeout = const Duration(seconds: 5)});

  final http.Client _http;
  final Duration timeout;

  /// Acepta "192.168.1.20" o "192.168.1.20:8787".
  static Uri base(String host) {
    final clean = host.trim().replaceFirst(RegExp('^https?://'), '');
    return Uri.parse(
      clean.contains(':') ? 'http://$clean' : 'http://$clean:$lanPort',
    );
  }

  Future<WaiterLink> pair({
    required String host,
    required String code,
    required String name,
  }) async {
    final json = await _call(
      'POST',
      base(host).replace(path: '/v1/pair'),
      const {},
      {'code': code, 'name': name},
    );
    return WaiterLink(
      host: host.trim(),
      deviceId: json['device_id']! as String,
      key: json['key']! as String,
      merchantName: json['merchant_name']! as String,
      registerName: json['register_name']! as String,
    );
  }

  Future<WaiterSession> signIn(WaiterLink link, String pin) async {
    final json = await _call('POST', _uri(link, '/v1/session'), _device(link), {
      'pin': pin,
    });
    final staff = json['staff']! as Map<String, Object?>;
    return WaiterSession(
      token: json['session']! as String,
      staffId: staff['id']! as String,
      name: staff['name']! as String,
      role: staff['role']! as String,
    );
  }

  /// Remitentes y frase del SMS de Bre-B; null si la caja no cobra por
  /// Bre-B. Solo pide la llave del equipo, no un PIN (RF-014-05).
  Future<BrebConfig?> brebConfig(WaiterLink link) async {
    final json = await _call(
      'GET',
      _uri(link, '/v1/breb'),
      _device(link),
      null,
    );
    final breb = json['breb'];
    return breb is Map<String, Object?> ? BrebConfig.fromJson(breb) : null;
  }

  /// Le pasa a la caja un SMS de pago ya leido (solo los datos de
  /// RNF-014-01).
  Future<bool> forwardSms(WaiterLink link, BrebSms sms) async {
    final json = await _call(
      'POST',
      _uri(link, '/v1/sms'),
      _device(link),
      sms.toJson(),
    );
    return json['matched'] == true;
  }

  Future<Map<String, Object?>> menu(WaiterLink link, WaiterSession s) =>
      _call('GET', _uri(link, '/v1/menu'), _headers(link, s), null);

  /// Pedidos de mesa abiertos y la version de la carta.
  Future<({int menuVersion, List<OrderView> orders})> state(
    WaiterLink link,
    WaiterSession s,
  ) async {
    final json = await _call(
      'GET',
      _uri(link, '/v1/state'),
      _headers(link, s),
      null,
    );
    return (
      menuVersion: json['menu_version']! as int,
      orders: [
        for (final o in json['orders']! as List<Object?>)
          OrderView.fromJson(o! as Map<String, Object?>),
      ],
    );
  }

  Future<OrderView> order(WaiterLink link, WaiterSession s, String id) =>
      _order('GET', link, s, '/v1/orders/$id', null);

  Future<OrderView> openTable(WaiterLink link, WaiterSession s, String table) =>
      _order('POST', link, s, '/v1/tables/open', {'table': table});

  Future<OrderView> addItem(
    WaiterLink link,
    WaiterSession s, {
    required String orderId,
    required String productId,
    required int quantity,
    required List<String> optionIds,
    String? note,
  }) => _order('POST', link, s, '/v1/orders/$orderId/items', {
    'product_id': productId,
    'quantity': quantity,
    'option_ids': optionIds,
    'note': note,
  });

  Future<OrderView> removeItem(
    WaiterLink link,
    WaiterSession s, {
    required String orderId,
    required String itemId,
  }) => _order(
    'POST',
    link,
    s,
    '/v1/orders/$orderId/items/$itemId/remove',
    const {},
  );

  Future<OrderView> send(WaiterLink link, WaiterSession s, String orderId) =>
      _order('POST', link, s, '/v1/orders/$orderId/send', const {});

  Future<OrderView> requestBill(
    WaiterLink link,
    WaiterSession s,
    String orderId,
  ) => _order('POST', link, s, '/v1/orders/$orderId/bill', const {});

  Future<OrderView> moveTable(
    WaiterLink link,
    WaiterSession s,
    String orderId,
    String table,
  ) => _order('POST', link, s, '/v1/orders/$orderId/move', {'table': table});

  Future<OrderView> _order(
    String method,
    WaiterLink link,
    WaiterSession s,
    String path,
    Map<String, Object?>? body,
  ) async {
    final json = await _call(method, _uri(link, path), _headers(link, s), body);
    return OrderView.fromJson(json['order']! as Map<String, Object?>);
  }

  Uri _uri(WaiterLink link, String path) => base(link.host).replace(path: path);

  Map<String, String> _device(WaiterLink link) => {
    headerDevice: link.deviceId,
    headerDeviceKey: link.key,
  };

  Map<String, String> _headers(WaiterLink link, WaiterSession s) => {
    ..._device(link),
    headerSession: s.token,
  };

  Future<Map<String, Object?>> _call(
    String method,
    Uri uri,
    Map<String, String> headers,
    Map<String, Object?>? body,
  ) async {
    final http.Response response;
    try {
      final request = http.Request(method, uri)
        ..headers.addAll({
          ...headers,
          if (body != null) 'content-type': 'application/json',
        });
      if (body != null) {
        request.body = jsonEncode(body);
      }
      response = await http.Response.fromStream(
        await _http.send(request).timeout(timeout),
      ).timeout(timeout);
    } on TimeoutException {
      throw const LanUnavailable();
    } on SocketException {
      throw const LanUnavailable();
    } on http.ClientException {
      throw const LanUnavailable();
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const LanUnavailable();
    }
    final json = decoded is Map<String, Object?>
        ? decoded
        : <String, Object?>{};
    if (response.statusCode >= 400) {
      throw LanRejected(
        json['error'] as String? ?? 'error',
        json['message'] as String? ?? 'La caja no acepto la peticion.',
      );
    }
    return json;
  }
}
