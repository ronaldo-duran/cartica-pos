/// Lo que comparten la caja principal y los celulares de los meseros por la
/// red del local (spec 011, ADR 0011).
library;

/// Puerto fijo de la caja principal.
const lanPort = 8787;

const headerDevice = 'x-cartica-device';
const headerDeviceKey = 'x-cartica-key';
const headerSession = 'x-cartica-session';

/// La caja principal no contesto: sin wifi, apagada o la app cerrada
/// (RF-012-08).
class LanUnavailable implements Exception {
  const LanUnavailable();

  @override
  String toString() => 'Sin conexion con la caja';
}

/// La caja principal contesto que no. [code] dice por que; [message] es
/// para mostrar.
class LanRejected implements Exception {
  const LanRejected(this.code, this.message);

  final String code;
  final String message;

  /// El dueno quito este celular o la llave ya no sirve (CA-011-02).
  bool get deviceRevoked => code == 'device_revoked';

  /// La sesion del mesero vencio: vuelve a pedir PIN.
  bool get sessionExpired => code == 'session_expired';

  @override
  String toString() => message;
}
