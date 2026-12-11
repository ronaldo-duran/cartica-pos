import 'dart:convert';
import 'dart:io';

import 'package:bcrypt/bcrypt.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Base en memoria para pruebas.
AppDatabase memoryDatabase() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}

/// Ejemplo del contrato de la API (docs/contracts/examples), el mismo que
/// usan las pruebas de la nube.
Map<String, Object?> contractExample(String name) =>
    jsonDecode(File('../docs/contracts/examples/$name.json').readAsStringSync())
        as Map<String, Object?>;

/// bcrypt barato para pruebas.
String pinHash(String pin) => BCrypt.hashpw(pin, BCrypt.gensalt(logRounds: 4));

/// Respuesta de vinculacion o bootstrap con una persona de PIN conocido.
Map<String, Object?> bootstrapJson({
  String merchantId = '01JF0000000000000000000000',
  List<Map<String, Object?>>? staff,
  bool withToken = false,
}) {
  final json = contractExample(withToken ? 'link-response' : 'bootstrap');
  (json['merchant']! as Map<String, Object?>)['id'] = merchantId;
  json['staff'] =
      staff ??
      [
        {
          'id': '01JF0000000000000000000002',
          'name': 'Ana',
          'role': 'owner',
          'pin_hash': pinHash('1111'),
          'is_active': true,
        },
      ];
  return json;
}

/// Cliente HTTP falso que responde segun la ruta.
class FakeCloud {
  final requests = <http.Request>[];
  final routes = <String, http.Response Function(http.Request)>{};
  bool offline = false;

  void on(String path, int status, Object? body) {
    routes[path] = (_) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
  }

  http.Client get client => MockClient((request) async {
    requests.add(request);
    if (offline) {
      throw http.ClientException('sin red');
    }
    final handler = routes[request.url.path];
    if (handler == null) {
      return http.Response('{}', 404);
    }
    return handler(request);
  });
}
