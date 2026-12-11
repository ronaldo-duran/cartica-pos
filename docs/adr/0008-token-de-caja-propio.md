# 0008. Token de caja con middleware propio, sin Sanctum

- **Estado:** aceptada (Ronaldo acepto lo recomendado el 2026-12-11)
- **Fecha:** 2026-12-11
- **Decide:** Ronaldo Duran

## Contexto

El plan 001 dejo abierto si la caja se autentica con Laravel Sanctum o con un
guard propio (T-001-05). La caja necesita:

- Un solo token por caja, que se reemplaza al vincularla otra vez.
- Que una caja revocada reciba un error que la distinga de un token
  desconocido, para avisar y conservar lo pendiente (CA-001-04).
- Que el token fije el comercio de la peticion para el aislamiento.

## Decision

Middleware propio `AuthenticateRegister`:

- Token `crt_` mas 40 caracteres aleatorios; en `registers.token_hash` solo el
  SHA-256.
- 401 `unauthenticated` o 401 `register_revoked`, segun el caso.
- Fija el comercio en `App\Support\Tenancy\Tenant`, que es lo que lee el
  global scope.

## Consecuencias

- Menos piezas y el comportamiento de la revocacion queda probado en
  `tests/Security/ApiAuthenticationTest.php`.
- Si algun dia hacen falta tokens con permisos distintos (meseros, spec 012),
  se revisa esta decision.

## Alternativas consideradas

- **Laravel Sanctum:** guarda varios tokens por usuario en otra tabla, no sabe
  de cajas revocadas y agregaria una dependencia para algo de 60 lineas.
- **Passport u OAuth:** demasiado para dispositivos propios del comercio.
