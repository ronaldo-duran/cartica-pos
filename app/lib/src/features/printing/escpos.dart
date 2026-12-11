import 'dart:convert';

import 'slips.dart';

/// Convierte las lineas en bytes ESC/POS, el lenguaje de las impresoras
/// termicas (RF-005-01). Usa la tabla WPC1252 para las tildes y la ene.
List<int> encodeEscPos(
  List<SlipLine> lines, {
  required int widthMm,
  bool cut = true,
  bool openDrawer = false,
}) {
  final out = <int>[
    0x1B, 0x40, // ESC @: reinicia
    0x1B, 0x74, 16, // ESC t 16: WPC1252
  ];
  final columns = columnsFor(widthMm);
  for (final line in lines) {
    if (line.isRule) {
      out
        ..addAll(_text('-' * columns))
        ..add(0x0A);
      continue;
    }
    out
      ..addAll([0x1B, 0x61, line.align == SlipAlign.center ? 1 : 0])
      ..addAll([0x1B, 0x45, line.bold ? 1 : 0])
      ..addAll([0x1D, 0x21, line.big ? 0x11 : 0x00])
      ..addAll(_text(line.text))
      ..add(0x0A);
  }
  out.addAll([0x1B, 0x45, 0, 0x1D, 0x21, 0, 0x1B, 0x61, 0]);
  if (openDrawer) {
    out.addAll([0x1B, 0x70, 0, 25, 250]); // ESC p: abre el cajon
  }
  out.addAll([0x1B, 0x64, 4]); // ESC d 4: avanza el papel
  if (cut) {
    out.addAll([0x1D, 0x56, 66, 0]); // GS V: corte parcial
  }
  return out;
}

/// Latin-1 coincide con WPC1252 en las letras del espanol; lo que no exista
/// sale como `?`.
List<int> _text(String text) => latin1.encode(
  String.fromCharCodes(text.runes.map((r) => r > 0xFF ? 0x3F : r)),
);
