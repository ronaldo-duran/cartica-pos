import 'package:cartica_pos/src/data/api/breb_models.dart';
import 'package:cartica_pos/src/features/breb/sms_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lectura de los SMS del banco (RF-014-06, RNF-014-01). Los textos son
/// inventados con la forma de los avisos comunes; ninguno es real.
void main() {
  final at = DateTime.utc(2026, 12, 11, 18, 5);
  const parser = BrebSmsParser(BrebConfig(senders: ['85954', '+57 891333']));

  BrebSms? read(String body, {String sender = '85954'}) =>
      parser.parse(sender: sender, body: body, receivedAt: at);

  test('lee pagos recibidos en los formatos comunes (CA-014-01)', () {
    final cases = {
      r'Recibiste $58.000 por Bre-B de PEPITO P. Ref 98765432 12/12/2026':
          58000,
      r'Te enviaron $ 58,000.00 desde Nequi a tu llave @asadero': 58000,
      'Bancolombia: Recibiste una transferencia por COP 120000 de JUAN': 120000,
      r'Abono a tu cuenta por $1.250.000 Bre-B Comprobante: AB12-CD34': 1250000,
      r'Pago recibido $3500': 3500,
    };
    cases.forEach((body, amount) {
      expect(read(body)?.amount, amount, reason: body);
    });
  });

  test('solo guarda remitente, valor, hora y 4 caracteres de la referencia (RNF-014-01)', () {
    final sms = read(r'Recibiste $58.000 de PEPITO PEREZ. Ref 98765432')!;
    expect(sms.reference, '5432');
    expect(sms.sender, '85954');
    expect(sms.receivedAt, at);
    final json = sms.toJson();
    expect(json.keys, {'sender', 'amount', 'received_at', 'reference_last4'});
    expect(json.values.join(' '), isNot(contains('PEPITO')));
    expect(BrebSms.fromJson(json).fingerprint, sms.fingerprint);
  });

  test('un remitente que no esta en la lista nunca confirma (CA-014-02)', () {
    expect(read(r'Recibiste $58.000', sender: '3001234567'), isNull);
    expect(read(r'Recibiste $58.000', sender: ''), isNull);
    // El remitente se compara sin espacios ni signos.
    expect(read(r'Recibiste $58.000', sender: '+57891333')?.amount, 58000);
  });

  test('compras, envios propios y retiros no cuentan como pago', () {
    expect(read(r'Enviaste $58.000 a JUAN por Bre-B'), isNull);
    expect(read(r'Compra por $58.000 en TIENDA'), isNull);
    expect(read(r'Recibiste... no, retiro de $58.000'), isNull);
    expect(read('Recibiste un mensaje sin valor'), isNull);
    expect(read(r'Recibiste $0'), isNull);
    expect(read('Tu clave es 123456'), isNull);
  });

  test('acepta la frase propia que configuro el dueno', () {
    const custom = BrebSmsParser(
      BrebConfig(senders: ['899'], phrase: 'Llegó plata'),
    );
    expect(
      custom
          .parse(sender: '899', body: r'LLEGO PLATA $9.900', receivedAt: at)
          ?.amount,
      9900,
    );
    expect(
      custom.parse(sender: '899', body: r'Saldo $9.900', receivedAt: at),
      isNull,
    );
  });

  test('saca el valor de varias formas de escribir pesos', () {
    expect(BrebSmsParser.amountIn(r'$58.000'), 58000);
    expect(BrebSmsParser.amountIn(r'$ 58,000.00'), 58000);
    expect(BrebSmsParser.amountIn('COP 58000'), 58000);
    expect(BrebSmsParser.amountIn('58000 pesos'), isNull);
    expect(BrebSmsParser.amountIn('sin valor'), isNull);
  });

  test('la configuracion trae el QR en bytes', () {
    const config = BrebConfig(qr: 'data:image/png;base64,iVBORw0KGgo=');
    expect(config.qrBytes, isNotEmpty);
    expect(const BrebConfig(qr: 'data:image/png;base64,%%%').qrBytes, isNull);
    expect(const BrebConfig().qrBytes, isNull);
    expect(BrebConfig.fromJson(config.toJson()).qr, config.qr);
  });
}
