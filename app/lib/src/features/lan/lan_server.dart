import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'lan_api.dart';
import 'lan_protocol.dart';

/// Servidor HTTP de la caja principal en la red del local (ADR 0011). Solo
/// corre mientras el modo principal esta activo.
class LanServer {
  LanServer(this.api);

  final LanApi api;
  HttpServer? _server;

  bool get running => _server != null;
  int? get port => _server?.port;

  Future<void> start({int port = lanPort, InternetAddress? address}) async {
    if (_server != null) {
      return;
    }
    final server = await HttpServer.bind(
      address ?? InternetAddress.anyIPv4,
      port,
      shared: true,
    );
    server.idleTimeout = const Duration(seconds: 30);
    _server = server;
    unawaited(server.forEach(_serve));
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  Future<void> _serve(HttpRequest request) async {
    final response = request.response;
    try {
      Object? body;
      if (request.method == 'POST') {
        // Las peticiones del mesero son pequenas: 64 KB de sobra.
        final bytes = <int>[];
        await for (final chunk in request) {
          bytes.addAll(chunk);
          if (bytes.length > 64 * 1024) {
            throw const FormatException('Peticion demasiado grande.');
          }
        }
        body = bytes.isEmpty ? null : jsonDecode(utf8.decode(bytes));
      }
      final headers = <String, String>{
        for (final name in [headerDevice, headerDeviceKey, headerSession])
          if (request.headers.value(name) != null)
            name: request.headers.value(name)!,
      };
      final result = await api.handle(
        request.method,
        request.uri.path,
        headers,
        body,
      );
      response.statusCode = result.status;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(result.body));
    } on FormatException catch (e) {
      response.statusCode = 400;
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({'error': 'bad_request', 'message': e.message}),
      );
    } finally {
      await response.close();
    }
  }
}

/// Direcciones de esta caja en la red local, para mostrarlas al dueno.
Future<List<String>> localAddresses() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  );
  return [
    for (final i in interfaces)
      for (final a in i.addresses)
        if (!a.isLoopback) a.address,
  ];
}
