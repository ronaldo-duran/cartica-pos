import 'dart:convert';
import 'dart:typed_data';

/// Datos de cobro por Bre-B que llegan con la carta (spec 014, campo `breb`
/// de `GET /api/v1/menu`).
class BrebConfig {
  const BrebConfig({this.key, this.qr, this.senders = const [], this.phrase});

  factory BrebConfig.fromJson(Map<String, Object?> json) => BrebConfig(
    key: json['key'] as String?,
    qr: json['qr'] as String?,
    senders: (json['senders'] as List<Object?>? ?? const []).cast<String>(),
    phrase: json['phrase'] as String?,
  );

  /// Llave Bre-B para mostrar al cliente.
  final String? key;

  /// QR como `data:image/png;base64,...`.
  final String? qr;

  /// Remitentes permitidos del SMS del banco (RF-014-06).
  final List<String> senders;

  /// Frase propia que trae el SMS de pago, si el banco usa otra.
  final String? phrase;

  Uint8List? get qrBytes {
    final value = qr;
    if (value == null) {
      return null;
    }
    final comma = value.indexOf(',');
    try {
      return base64Decode(comma < 0 ? value : value.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }

  Map<String, Object?> toJson() => {
    'key': key,
    'qr': qr,
    'senders': senders,
    'phrase': phrase,
  };
}
