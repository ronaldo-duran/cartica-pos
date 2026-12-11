# 004 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- Tabla `register_events`: el `id` es el ULID de la caja y es la llave de
  idempotencia. Guarda hora de la caja, hora de recepcion, desfase del
  reloj, marca de revision y `payload`. El modelo `RegisterEvent` lanza
  error si alguien intenta editar o borrar.
- Tabla `rejected_events` con el evento tal como llego y el motivo, unica
  por caja y ULID para que un reenvio no repita filas.
- `registers.last_synced_at` y el scope `stale()` para las cajas atrasadas.
- `POST /api/v1/events` (`EventsController`, `UploadEventsRequest`,
  middleware `EnsureSupportedApp`). La accion `IngestEvents` valida cada
  evento aparte y guarda cada aceptado con su efecto en una transaccion.
- Cada tipo de evento tiene un manejador (`EventHandler`) registrado en
  `EventHandlers`. Esta spec trae `product.availability_changed`, que
  aplica el agotado de la caja si es mas reciente que el de la nube.
- Panel: Actividad (eventos por caja, filtro de revision), Rechazados (con
  contador) y en Cajas la columna "Ultima sincronizacion" con contador de
  atrasadas.

## 2. App

- Esquema 3: `outbox.rejected_reason` para la cuarentena.
- `OutboxUploader`: lotes de 100 en orden de ULID; marca enviados,
  cuarentena los rechazados y purga lo enviado hace mas de 30 dias.
- `SyncService`: una vuelta sube y, una vez por minuto, pide bootstrap y
  carta. Traduce los errores a `SyncOutcome`.
- `SyncLoop` con `Backoff` (1 s a 5 min) y `poke()`; `main` lo llama cuando
  entra un evento a la bandeja.
- `SyncStatusBar` en las pantallas de PIN, inicio y carta.

## 3. Pruebas

| Capa | Que |
| --- | --- |
| Nube API | contrato, reenvio, 200 en orden, cuarentena, errores por evento, lotes mal formados, desfase, version |
| Nube efecto | agotado: gana el mas reciente, desfase, otro comercio, inmutabilidad |
| Nube panel | actividad, rechazados, cajas atrasadas, solo lectura |
| Nube seguridad | token, revocada, no se puede subir a nombre de otra caja |
| App | lotes, contrato, cuarentena, cortes de red en cada lote, purga, vuelta completa, backoff, barra de estado, migracion 2 a 3 |
