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

### `GET /api/v1/app-version` (spec 009)

Con token. Salida 200: `examples/app-version.json`. Ultima version publicada
para la plataforma de la caja (`latest`, o `null` si no hay ninguna) y la
version minima que la nube acepta. La caja revisa al arrancar y cada 6
horas, descarga `url`, compara la huella `sha256` y solo entonces instala.
La minima tambien sale en `ping` y en el error 426 de `events`; es la mayor
entre la configurada en la nube y la que pide la ultima version publicada.

### `GET /api/v1/menu?since=N` (spec 002)

Con token. `since` es la version de carta que tiene la caja (`-1` o vacio si
no tiene ninguna).

- Si la carta no cambio: `examples/menu-unchanged.json`.
- Si cambio: la carta **completa** en `examples/menu.json`. La caja la aplica
  entera en una transaccion o no la aplica (CA-002-02).

Notas:

- Solo viajan categorias, productos y opciones activos. Lo que falta en la
  respuesta se borra de la caja (RF-002-08).
- `station_id` puede ser `null` (el producto no genera comanda).
- `sold_out_changed_at` puede ser `null` si nunca se marco agotado. La caja
  compara esa hora con sus propios cambios sin subir y gana el mas reciente
  (RF-002-09).
- `floor` es el plano del restaurante (spec 017): salones con sus mesas
  activas y elementos fijos (`wall`, `bar`, `door`, `kitchen`, `restroom`,
  `plant`), en celdas de la cuadricula. Lista vacia si el comercio no lo
  armo. El nombre de la mesa es el `table_label` del pedido.
- `breb` (spec 014) trae la llave, el QR como `data:image/png;base64,...`,
  los remitentes permitidos del SMS y la frase propia; es `null` si el
  comercio no cobra por Bre-B. Cambiarlo en el panel sube la version.

### `POST /api/v1/events` (spec 004)

Con token y con la cabecera `X-App-Version: x.y.z`. Entrada:
`examples/events-request.json`; salida 200: `examples/events-response.json`.

- Lotes de 1 a 100 eventos, en el orden en que pasaron. Mas de 100 o un lote
  sin `sent_at` responde 422 y no guarda nada.
- `sent_at` es la hora de la caja al mandar el lote. La nube calcula el
  desfase del reloj de la caja con ella; si pasa de 10 minutos marca los
  eventos para revision y corrige la hora al aplicarlos (RF-004-05).
- Cada evento sale con un estado propio:
  - `accepted`: guardado y aplicado.
  - `duplicate`: ya estaba guardado; la caja lo da por enviado (RF-004-04).
  - `rejected`: no se guardo; `error` dice por que. La caja lo deja en
    cuarentena y sigue con los demas (RF-004-06).
- Errores de un evento: `invalid_envelope: <campos>`, `unsupported_schema`,
  `unknown_type`, `unknown_staff`, `invalid_payload: <campos>`,
  `id_conflict` (el ULID ya existe en otra caja).
- Version de la app menor a la minima, o sin cabecera: 426 con
  `examples/error-app-outdated.json`. La caja conserva lo pendiente y pide
  actualizar (RF-004-09).

## Eventos, esquema 1

Todo evento lleva `id` (ULID de la caja), `type`, `schema_version`,
`occurred_at` (hora de la caja, ISO 8601 en UTC), `staff_id` (quien estaba
en la caja, o `null`) y `payload`.

| Tipo | `payload` | Efecto en la nube | Spec |
| --- | --- | --- | --- |
| `product.availability_changed` | `product_id`, `is_sold_out` | Gana el cambio mas reciente contra `sold_out_changed_at` | 002 |
| `shift.opened` | `shift_id`, `opening_cash` | Crea el turno; rechaza `shift_exists` o `shift_already_open` | 006 |
| `cash.moved` | `shift_id`, `movement_id`, `direction` (`in` o `out`), `amount`, `reason` | Guarda el movimiento; rechaza `unknown_shift` o `shift_closed` | 006 |
| `shift.closed` | `shift_id`, `counted` (por medio: `cash`, `transfer`, `card`, `breb`), `expected` | Guarda lo contado; lo esperado lo recalcula la nube | 006 |
| `order.created` | `order_id`, `number`, `sequence`, `shift_id`, `kind` (`table`, `counter`, `takeout`, `delivery`), `table_label`, `customer` (`name`, `phone`, `address`), `delivery_fee` | Crea el pedido; rechaza `order_exists`, `sequence_taken`, `unknown_shift` | 003 |
| `order.item_added` | `order_id`, `item_id`, `batch`, `product_id`, `name`, `unit_price`, `quantity`, `modifiers` (`option_id`, `name`, `price`), `note`, `station_id` | Agrega el item; la nube recalcula el valor de la linea | 003 |
| `order.item_removed` | `order_id`, `item_id`, `was_sent`, `reason` (obligatorio si `was_sent`) | Marca el item quitado o anulado | 003, 006 |
| `order.sent` | `order_id`, `batch`, `item_ids` | Marca la tanda como enviada a cocina | 003, 005 |
| `order.discount_applied` | `order_id`, `kind` (`amount` o `percent`), `value`, `amount`, `reason` | Solo el dueno; rechaza `not_allowed` | 003 |
| `order.paid` | `order_id`, `shift_id`, `total`, `payments` (`method`: `cash`, `transfer`, `card` o `breb`; `amount`; en `breb`, `confirmation` `sms` o `manual` y `sms` con `sender`, `received_at` y `reference_last4`), `cash_tendered`, `change` | Los pagos deben sumar el total (`payment_mismatch`); el efectivo va sin vueltas | 003, 014 |
| `order.voided` | `order_id`, `was_paid`, `reason` | Un cobrado solo lo anula el dueno; los pagos dejan de sumar | 003, 006 |
| `order.carried_over` | `order_id`, `from_shift_id` | El pedido queda sin turno; el siguiente `shift.opened` de la caja lo adopta | 006 |
| `order.bill_requested` | `order_id` | Marca la cuenta pedida; un `order.item_added` posterior la quita | 012 |
| `order.table_changed` | `order_id`, `from`, `to` | Pasa el pedido de mesa; rechaza `not_a_table` si no es de mesa | 012 |

Todos los eventos de pedido responden `unknown_order` si el pedido no es de
esa caja y `order_not_open` si ya se cobro o anulo.

Cada spec que agrega un tipo lo suma a esta tabla.
