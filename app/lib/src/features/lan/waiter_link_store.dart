import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'lan_client.dart';

/// Donde guarda el celular del mesero su llave de la caja principal: el
/// almacenamiento seguro del sistema, como el token de caja.
abstract interface class WaiterLinkStore {
  Future<WaiterLink?> read();
  Future<void> write(WaiterLink link);
  Future<void> clear();
}

class SecureWaiterLinkStore implements WaiterLinkStore {
  SecureWaiterLinkStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'waiter_link';

  final FlutterSecureStorage _storage;

  @override
  Future<WaiterLink?> read() async {
    final raw = await _storage.read(key: _key);
    return raw == null
        ? null
        : WaiterLink.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  @override
  Future<void> write(WaiterLink link) =>
      _storage.write(key: _key, value: jsonEncode(link.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Para pruebas.
class MemoryWaiterLinkStore implements WaiterLinkStore {
  WaiterLink? link;

  @override
  Future<WaiterLink?> read() async => link;

  @override
  Future<void> write(WaiterLink link) async => this.link = link;

  @override
  Future<void> clear() async => link = null;
}
