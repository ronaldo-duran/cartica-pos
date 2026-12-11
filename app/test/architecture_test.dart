import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// La interfaz nunca habla con la red: pasa por repositorios y servicios
/// (plan 001, seccion 1). Asi la caja sigue vendiendo sin internet
/// (constitucion, principio 1).
void main() {
  final uiFiles = Directory('lib/src/ui')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));

  test('hay pantallas que revisar', () {
    expect(uiFiles, isNotEmpty);
  });

  for (final file in uiFiles) {
    test('${file.path} no importa http ni el cliente de la API', () {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:http/')));
      expect(source, isNot(contains('api/api_client.dart')));
      expect(source, isNot(contains('package:drift')));
    });
  }
}
