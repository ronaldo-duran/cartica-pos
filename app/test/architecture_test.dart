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

  test('los textos llevan tildes (RF-018-12)', () {
    final text = RegExp("'[^']* [^']*'");
    final missing = RegExp(
      r'\b(aqui|codigo|conexion|sesion|dueno|telefono|direccion|numero|pagina|'
      r'tambien|todavia|minimo|maximo|valido|invalido|vacio|version nueva|'
      r'peticion|electronica|estacion|impresion|actualizacion|respondio|'
      r'quedo|salio|ya no esta|no esta)\b',
      caseSensitive: false,
    );
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (f) =>
              f.path.endsWith('.dart') &&
              !f.path.endsWith('.g.dart') &&
              // Ahi van las palabras de los SMS, sin tildes a proposito.
              !f.path.endsWith('sms_parser.dart'),
        );
    for (final file in files) {
      for (final line in file.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) {
          continue;
        }
        for (final m in text.allMatches(line)) {
          expect(
            missing.hasMatch(m[0]!),
            isFalse,
            reason: '${file.path}: ${m[0]}',
          );
        }
      }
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
