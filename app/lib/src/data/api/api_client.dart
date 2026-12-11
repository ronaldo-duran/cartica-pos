import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_errors.dart';
import 'event_models.dart';
import 'menu_models.dart';
import 'models.dart';

export 'api_errors.dart';
export 'event_models.dart';

/// Cliente de la API v1 de la nube. Solo lo usan los servicios de
/// sincronizacion, nunca la interfaz (plan 001, seccion 1).
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required http.Client httpClient,
    this.appVersion = '0.0.0',
    this.timeout = const Duration(seconds: 15),
  }) : _http = httpClient;

  final String baseUrl;

  /// Va en `X-App-Version` en cada peticion (RF-004-09).
  final String appVersion;
  final Duration timeout;
  final http.Client _http;

  Future<LinkResultDto> link({
    required String code,
    required String deviceName,
    required String platform,
    required String appVersion,
  }) async {
    final json = await _send(
      'POST',
      '/api/v1/registers/link',
      body: {
        'code': code,
        'device_name': deviceName,
        'platform': platform,
        'app_version': appVersion,
      },
    );
    return LinkResultDto.fromJson(json);
  }

  Future<BootstrapDto> bootstrap(String token) async => BootstrapDto.fromJson(
    await _send('GET', '/api/v1/bootstrap', token: token),
  );

  /// Carta si cambio desde [since] (spec 002).
  Future<MenuDto> menu(String token, {required int since}) async =>
      MenuDto.fromJson(
        await _send('GET', '/api/v1/menu?since=$since', token: token),
      );

  /// Sube un lote de eventos (spec 004). Devuelve un resultado por evento.
  Future<EventUploadDto> uploadEvents(
    String token, {
    required DateTime sentAt,
    required List<OutgoingEvent> events,
  }) async => EventUploadDto.fromJson(
    await _send(
      'POST',
      '/api/v1/events',
      token: token,
      body: {
        'sent_at': sentAt.toUtc().toIso8601String(),
        'events': [for (final event in events) event.toJson()],
      },
    ),
  );

  /// Ultima version y minima compatible (spec 009).
  Future<AppVersionDto> appVersionInfo(String token) async =>
      AppVersionDto.fromJson(
        await _send('GET', '/api/v1/app-version', token: token),
      );

  Future<PingDto> ping(String token) async =>
      PingDto.fromJson(await _send('GET', '/api/v1/ping', token: token));

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['Accept'] = 'application/json'
      ..headers['X-App-Version'] = appVersion;
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(timeout),
      );
    } on SocketException {
      throw const ApiOffline();
    } on TimeoutException {
      throw const ApiOffline();
    } on http.ClientException {
      throw const ApiOffline();
    }

    final decoded = response.body.isEmpty
        ? <String, Object?>{}
        : jsonDecode(response.body);
    final json = decoded is Map<String, Object?>
        ? decoded
        : <String, Object?>{};

    switch (response.statusCode) {
      case >= 200 && < 300:
        return json;
      case 401:
        throw json['error'] == 'register_revoked'
            ? const ApiRegisterRevoked()
            : const ApiUnauthenticated();
      case 422:
        final errors = <String, List<String>>{};
        final raw = json['errors'];
        if (raw is Map<String, Object?>) {
          for (final entry in raw.entries) {
            final list = entry.value;
            errors[entry.key] = list is List<Object?>
                ? list.whereType<String>().toList()
                : <String>[];
          }
        }
        throw ApiValidation(
          json['message'] is String
              ? json['message']! as String
              : 'Datos invalidos.',
          errors,
        );
      case 426:
        throw ApiAppOutdated(
          json['min_app_version'] is String
              ? json['min_app_version']! as String
              : '',
        );
      default:
        throw ApiServerError(response.statusCode);
    }
  }
}
