# Contrato de la API v1

La caja habla con la nube por HTTPS y JSON. Este documento es la fuente de la
verdad del contrato; los ejemplos de `examples/` los usan las pruebas de los
dos lados (Pest en `cloud/` y flutter_test en `app/`), asi que un cambio de
formato rompe las dos suites a la vez.

## Reglas generales

- Prefijo `/api/v1`. Un cambio que rompe a las cajas instaladas va a `/api/v2`.
- Fechas en UTC con formato ISO 8601 y `Z` final.
- Dinero en enteros de pesos colombianos.
- Identificadores ULID en texto.
- Autenticacion de la caja: `Authorization: Bearer crt_...`.
- Errores de validacion: 422 con `message` y `errors` por campo (formato de
  Laravel).
- Errores de autenticacion: 401 con `{"error": "<codigo>"}`.

| Codigo de error | Significado | Que hace la caja |
| --- | --- | --- |
| `unauthenticated` | Sin token o token desconocido | Pide vincular otra vez |
| `register_revoked` | El dueno revoco esta caja | Avisa, conserva lo pendiente y pide vincular otra vez |

## Endpoints

### `POST /api/v1/registers/link` (spec 001)

Publico, limite de 5 por minuto por IP.

Entrada:

```json
{
  "code": "ABCD2345",
  "device_name": "Tablet Samsung",
  "platform": "android",
  "app_version": "0.1.0"
}
```

- `code`: el de 8 caracteres que muestra el panel. Se aceptan minusculas,
  espacios y guiones.
- `platform`: `android` o `windows`.

Salida 201: `examples/link-response.json`. El `token` solo viaja en esta
respuesta; la nube guarda su SHA-256.

### `GET /api/v1/bootstrap` (spec 001)

Con token. Salida 200: `examples/bootstrap.json`. Incluye a las personas
inactivas con `is_active: false` para que la caja las saque de su copia.

### `GET /api/v1/ping` (spec 001)

Con token. Salida 200: `examples/ping.json`. La caja usa `server_time` para
medir el desfase de su reloj y `min_app_version` para avisar que debe
actualizarse.
