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

  test('los colores solo se escriben en ui/theme (RF-018-01)', () {
    for (final file in uiFiles.where((f) => !f.path.contains('/theme/'))) {
      expect(
        RegExp(r'Color\(0x|\bColors\.').hasMatch(file.readAsStringSync()),
        isFalse,
        reason: file.path,
      );
    }
  });

  test('el dinero nunca es double (RNF-002-02)', () {
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in sources) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('RealColumn')), reason: file.path);
      expect(
        RegExp(r'double\s+(price|total|amount|subtotal)').hasMatch(source),
        isFalse,
        reason: file.path,
      );
    }
  });
}
