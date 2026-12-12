import '../../data/api/breb_models.dart';

/// Lo que se guarda de un SMS de pago: remitente, valor, hora y los ultimos
/// 4 caracteres de la referencia. Nunca el texto ni el nombre de quien paga
/// (RNF-014-01).
class BrebSms {
  const BrebSms({
    required this.sender,
    required this.amount,
    required this.receivedAt,
    this.reference,
  });

  factory BrebSms.fromJson(Map<String, Object?> json) => BrebSms(
    sender: json['sender']! as String,
    amount: json['amount']! as int,
    receivedAt: DateTime.parse(json['received_at']! as String),
    reference: json['reference_last4'] as String?,
  );

  final String sender;
  final int amount;
  final DateTime receivedAt;

  /// Ultimos 4 caracteres de la referencia, si el SMS la trae.
  final String? reference;

  /// Un mismo SMS no confirma dos pagos (RF-014-02).
  String get fingerprint =>
      '$sender|$amount|${receivedAt.millisecondsSinceEpoch}|$reference';

  Map<String, Object?> toJson() => {
    'sender': sender,
    'amount': amount,
    'received_at': receivedAt.toUtc().toIso8601String(),
    'reference_last4': reference,
  };
}

/// Lee los SMS de "pago recibido" de los bancos (RF-014-06). Solo cuenta un
/// SMS de un remitente permitido que hable de dinero que **entra**; los de
/// compras, retiros o envios propios no confirman nada.
class BrebSmsParser {
  const BrebSmsParser(this.config);

  final BrebConfig config;

  static const _incoming = [
    'recibiste',
    'recibio',
    'te envio',
    'te enviaron',
    'te transfirio',
    'te transfirieron',
    'te consigno',
    'te consignaron',
    'abono',
    'abonaron',
    'pago recibido',
    'transferencia recibida',
    'ingreso',
  ];

  static const _outgoing = [
    'enviaste',
    'transferiste',
    'pagaste',
    'compra',
    'retiro',
    'retiraste',
    'debito',
    'cargo',
  ];

  static final _money = RegExp(
    r'(?:\$|cop|pesos)\s*([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]+)(?:[.,]([0-9]{1,2}))?(?![0-9])',
  );

  static final _reference = RegExp(
    r'(?:ref(?:erencia)?|comprobante|aprobacion|transaccion)\.?\s*(?:no\.?|nro\.?|#|:)?\s*([a-z0-9-]{4,})',
  );

  static String normalizeSender(String sender) =>
      sender.replaceAll(RegExp('[^A-Za-z0-9]'), '').toLowerCase();

  bool senderAllowed(String sender) {
    final clean = normalizeSender(sender);
    return clean.isNotEmpty &&
        config.senders.any((s) => normalizeSender(s) == clean);
  }

  /// El pago que describe el SMS, o null si no es un pago recibido de un
  /// remitente permitido.
  BrebSms? parse({
    required String sender,
    required String body,
    required DateTime receivedAt,
  }) {
    if (!senderAllowed(sender)) {
      return null;
    }
    final text = _plain(body);
    final phrase = config.phrase == null ? '' : _plain(config.phrase!).trim();
    final incoming =
        _incoming.any(text.contains) ||
        (phrase.isNotEmpty && text.contains(phrase));
    if (!incoming || _outgoing.any(text.contains)) {
      return null;
    }
    final amount = amountIn(text);
    if (amount == null || amount <= 0) {
      return null;
    }
    final ref = _reference.firstMatch(text)?.group(1)?.replaceAll('-', '');
    return BrebSms(
      sender: normalizeSender(sender),
      amount: amount,
      receivedAt: receivedAt,
      reference: ref == null || ref.length < 4
          ? null
          : ref.substring(ref.length - 4).toUpperCase(),
    );
  }

  /// El primer valor en pesos del texto: "$58.000", "$ 58,000.00",
  /// "COP 58000".
  static int? amountIn(String text) {
    final match = _money.firstMatch(_plain(text));
    if (match == null) {
      return null;
    }
    final digits = match.group(1)!.replaceAll(RegExp('[.,]'), '');
    return int.tryParse(digits);
  }

  static String _plain(String text) {
    const from = 'áéíóúüñÁÉÍÓÚÜÑ';
    const to = 'aeiouunAEIOUUN';
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final i = from.indexOf(char);
      buffer.write(i < 0 ? char : to[i]);
    }
    return buffer.toString().toLowerCase();
  }
}
