# Contrato con Cartica, v1

API que Cartica (repositorio `cartica-online`) ofrece para que la nube del POS
publique la carta (spec 008, ADR 0004). Solo la nube del POS la usa: la caja
nunca habla con Cartica. Este documento y la spec de integracion de
`cartica-online` deben decir lo mismo (RNF-008-03); los ejemplos de
`examples/cartica-*.json` los usan las pruebas de la nube.

## Reglas generales

- Base `https://<cartica>/api/pos/v1/`. La nube la lee de `CARTICA_API_URL`.
- Autenticacion: `Authorization: Bearer <token>`. El dueno genera el token en
  el panel de su comercio en Cartica, una sola conexion activa por comercio.
  La nube lo guarda cifrado y nunca lo escribe en logs.
- JSON, fechas en UTC con `Z`, dinero en enteros de pesos.
- Cada elemento de la carta viaja con `external_id`: el ULID del POS. Cartica
  lo usa para saber que crear, que actualizar y que borrar.
- Limite sugerido: 60 peticiones por minuto por token; si se pasa, 429.

| Respuesta | Que hace el POS |
| --- | --- |
| 2xx | Sigue |
| 401 | Muestra "Cartica rechazo el token" y no reintenta |
| 404 en disponibilidad | Lo ignora: la carta completa traera el producto |
| 422 | Muestra el `message` de Cartica y no reintenta |
| 429, 5xx, sin respuesta | Reintenta con espera creciente hasta 1 hora |

## Endpoints

### `GET merchant`

Verifica el token y dice a que comercio pertenece.

```json
{
  "id": "42",
  "name": "La Esquina",
  "menu_url": "https://cartica.example/la-esquina",
  "product_limit": 25
}
```

`product_limit` es el tope del plan (Gratis: 25) o `null` sin tope. Cartica
muestra los primeros productos en el orden de la carta.

### `GET menu`

La carta que hoy tiene Cartica, para traerla a un POS sin carta. Ejemplo en
`examples/cartica-menu.json`. Los `external_id` vienen en `null` mientras la
carta no haya salido del POS. `photo_url` y `logo_url` son direcciones
`https` publicas: el POS descarga cada foto, la recodifica y desde ese
momento la foto vive en el POS.

### `PUT menu`

Reemplaza la carta de Cartica por la del POS. Ejemplo en
`examples/cartica-menu-publish.json`.

- `version` crece con cada cambio. Cartica ignora una version menor o igual
  a la que ya aplico y responde igual 200.
- Lo que no venga en el cuerpo se borra en Cartica (o se oculta, segun
  decida su spec). El perfil, el horario y los colores no se tocan.
- `photo_url` de cada producto y `logo_url` del comercio son direcciones
  publicas del POS, WebP de maximo 1200 px. El nombre del archivo es
  aleatorio y cambia con cada foto nueva, asi que Cartica solo descarga cuando
  la direccion cambia, y la recodifica a sus propias variantes. `null` quita
  la foto.
- Desde la primera publicacion, la carta queda bloqueada para edicion en el
  panel de Cartica hasta que el POS la libere.

Respuesta:

```json
{ "applied_version": 7 }
```

### `PUT products/{external_id}/availability`

Agotado o disponible de un producto, al instante.

```json
{ "is_sold_out": true, "changed_at": "2026-12-11T14:59:55Z" }
```

Cartica ignora un cambio con `changed_at` mas viejo que el que ya tiene.
Responde 204, o 404 si aun no conoce el producto.

### `DELETE link`

El POS se desconecta: Cartica revoca el token y vuelve a dejar editar la
carta en su panel. Responde 204 (o 404 si ya no existia).
