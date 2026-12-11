# 008 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado en el POS
- **Fecha:** 2026-12-11

## 1. Nube

- Tabla `cartica_connections` (una por comercio, token con cast
  `encrypted` y oculto) y modelo `CarticaConnection`.
- `App\Support\Cartica`:
  - `CarticaClient`: las cinco llamadas del contrato, con los errores
    traducidos a mensajes para el dueno y la marca de si se reintenta.
  - `CarticaMenu`: la carta activa con `external_id`, fotos y logo; y los
    productos por fuera del tope del plan.
  - `CarticaPublisher`: pone en cola la carta (con espera de 10 s) y los
    agotados, solo si el comercio ya hizo la primera publicacion.
  - `CarticaImport`: trae la carta de Cartica a un POS sin productos, con
    sus fotos.
- Trabajos `PublishMenuToCartica` (unico por comercio, reintentos hasta 1 h)
  y `PublishAvailabilityToCartica`.
- Ganchos: `MenuVersion::bump` publica la carta; `Product::saved` publica el
  agotado; `Merchant::updated` sube la version cuando cambia el logo.
- `App\Support\Photos\PhotoStore`: valida por contenido, recodifica a WebP y
  guarda con nombre aleatorio.
- Pagina "Cartica" del panel: conectar, estado, errores, tope del plan,
  traer, publicar y desconectar.

## 2. Contrato

- `docs/contracts/cartica-v1.md` y los ejemplos `cartica-menu.json` y
  `cartica-menu-publish.json`.

## 3. Pendiente fuera de este repositorio

- Spec y API en `cartica-online` que cumplan el contrato, incluido el
  bloqueo de la carta en su panel mientras el POS la publica.
