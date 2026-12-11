/// Algo salio mal hablando con la nube.
sealed class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sin red, o la nube no respondio. La caja sigue vendiendo.
class ApiOffline extends ApiException {
  const ApiOffline() : super('Sin conexion con la nube.');
}

/// El token no sirve: hay que vincular la caja otra vez.
class ApiUnauthenticated extends ApiException {
  const ApiUnauthenticated() : super('La caja no esta vinculada.');
}

/// El dueno revoco esta caja (CA-001-04).
class ApiRegisterRevoked extends ApiException {
  const ApiRegisterRevoked() : super('Esta caja fue revocada desde el panel.');
}

/// La nube rechazo los datos (422).
class ApiValidation extends ApiException {
  const ApiValidation(super.message, this.errors);

  final Map<String, List<String>> errors;
}

/// Cualquier otra respuesta inesperada.
class ApiServerError extends ApiException {
  const ApiServerError(this.statusCode)
    : super('La nube respondio con un error ($statusCode).');

  final int statusCode;
}

/// La nube ya no acepta esta version de la app (RF-004-09). Lo pendiente se
/// queda en la caja hasta actualizar.
class ApiAppOutdated extends ApiException {
  const ApiAppOutdated(this.minVersion)
    : super('Actualiza la app para seguir sincronizando.');

  final String minVersion;
}
