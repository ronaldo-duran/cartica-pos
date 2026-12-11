# 004 · Sincronizacion entre la caja y la nube

- **Estado:** Implementada (RNF-004-02 y RNF-004-03 sin prueba de carga todavia)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001, ADR 0002

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

La caja guarda cada venta como un evento y lo sube a la nube cuando hay
conexion, sin perderlo ni duplicarlo. Es la pieza que hace posible el
principio 1 de la constitucion ("la caja nunca deja de vender") sin que el
dueno pierda el control desde el panel.

## 2. Objetivos

- Cero eventos perdidos o duplicados en las pruebas de cortes de red.
- Con conexion, una venta aparece en el panel en menos de 10 segundos.
- La caja siempre dice si esta en linea y cuanto tiene pendiente.

### Fuera de alcance

- Sincronizacion entre cajas sin internet (spec 011, caja principal).
- Edicion concurrente de la carta (solo se edita en la nube).

## 3. Historias de usuario

### HU-004-01 · Subir lo que se vendio

Como **dueno** quiero que lo vendido en cada caja llegue a la nube solo, para
verlo en el panel.

### HU-004-02 · Saber si estoy en linea

Como **cajero** quiero ver si la caja esta conectada y cuanto falta por subir.

### HU-004-03 · No perder ventas

Como **dueno** quiero que me avisen si una caja lleva mucho tiempo sin
sincronizar, para no perder ventas si el equipo se dana.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-004-01 | Cada evento lleva ULID creado en la caja, tipo, version del esquema, comercio, caja, usuario, hora de la caja y sus datos. | HU-004-01 | Alta |
| RF-004-02 | Los eventos se guardan en una bandeja de salida local en la misma transaccion que el cambio que representan. | HU-004-01 | Alta |
| RF-004-03 | La caja sube los eventos en orden, por lotes de hasta 100, en cuanto hay conexion. | HU-004-01 | Alta |
| RF-004-04 | La nube acepta cada evento una sola vez por su ULID; reenviarlo devuelve exito sin duplicar. | HU-004-01 | Alta |
| RF-004-05 | La nube guarda la hora de la caja y la hora de recepcion; si difieren mas de 10 minutos marca el evento para revision. | HU-004-01 | Media |
| RF-004-06 | La nube rechaza un lote con un evento invalido indicando cual; la caja deja ese evento en cuarentena y sigue con los demas. | HU-004-01 | Alta |
| RF-004-07 | La caja muestra en todo momento: en linea o sin conexion, eventos pendientes y hora de la ultima sincronizacion. | HU-004-02 | Alta |
| RF-004-08 | La caja avisa si lleva mas de 24 horas sin sincronizar; el panel muestra las cajas atrasadas. | HU-004-03 | Alta |
| RF-004-09 | La nube rechaza versiones de app que ya no son compatibles con el esquema de eventos, y la caja lo explica sin perder lo pendiente (spec 009). | HU-004-01 | Alta |
| RF-004-10 | Los reintentos esperan cada vez mas (1 s, 2 s, 4 s, hasta 5 min) para no saturar la red. | HU-004-01 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-004-01 | Ningun evento se pierde ni se duplica al cortar la red en cualquier punto. | Prueba automatizada que corta en cada paso |
| RNF-004-02 | La caja guarda al menos 30 dias de eventos sin internet sin degradarse. | Prueba de carga local |
| RNF-004-03 | La nube procesa 50 lotes por segundo en el VPS objetivo. | Prueba de carga |
| RNF-004-04 | El contrato de eventos esta versionado y documentado en `docs/contracts/`. | Revision |

## 6. Modelo conceptual

- **Evento**: hecho inmutable. Tipos de la fase 1: pedido creado, item
  agregado, item quitado, pago registrado, descuento aplicado, pedido anulado,
  agotado cambiado, turno abierto, movimiento de efectivo, turno cerrado.
- **Bandeja de salida**: eventos pendientes en la caja.
- **Cuarentena**: eventos que la nube rechazo, para revision.

## 7. Criterios de aceptacion

### CA-004-01 · Reenvio sin duplicar (RF-004-04)

- **Dado** un lote que la nube guardo pero cuya respuesta no llego a la caja
- **Cuando** la caja lo reenvia
- **Entonces** la nube responde exito y el panel muestra cada venta una vez.

### CA-004-02 · Un dia sin internet (RF-004-02, RF-004-03)

- **Dado** una caja que vende 200 pedidos sin internet
- **Cuando** vuelve la conexion
- **Entonces** los 200 aparecen en el panel en orden y la caja queda en cero
  pendientes.

### CA-004-03 · Evento invalido (RF-004-06)

- **Dado** un lote con un evento corrupto en la posicion 3
- **Cuando** la caja lo sube
- **Entonces** los demas se aceptan, el 3 queda en cuarentena y el panel lo
  muestra.

## 8. Consideraciones de seguridad y privacidad

- La API de sincronizacion exige el token de la caja y solo acepta eventos de
  su propio comercio y de su propia caja.
- Limite de peticiones por caja.
- Los datos del cliente de un domicilio viajan cifrados en transito (HTTPS) y
  no se escriben en logs.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-004-01 | ¿Cuanto tiempo se guardan los eventos en la nube? Se propone indefinido mientras el comercio este activo; la DIAN pide conservar soportes contables varios anos. | Ronaldo, con contador | Resuelta 2026-12-11 (recomendado): indefinido mientras el comercio este activo. Que pasa al cancelar la cuenta se define en la spec 010 con el contador |

## 10. Cambios al implementar

- **RF-004-05.** Comparar la hora del evento con la de recepcion marcaria
  todo lo vendido sin internet. Lo que se compara es el reloj de la caja
  contra el de la nube **al subir el lote**: la caja manda `sent_at` y la
  nube guarda el desfase en cada evento. Si pasa de 10 minutos, el evento
  queda para revision y la hora se corrige al aplicarlo.
- **RF-004-06.** El lote no se rechaza entero: cada evento vuelve con su
  estado (`accepted`, `duplicate` o `rejected`). Un lote mal formado (sin
  `sent_at`, vacio o con mas de 100) si responde 422 y no guarda nada.
- **RF-004-09.** La version viaja en la cabecera `X-App-Version`. Sin ella,
  o menor a la minima, la nube responde 426 `app_outdated`.
- **RF-004-03.** Ademas de la vuelta de cada minuto, la caja sube en cuanto
  guarda un evento, para cumplir los 10 segundos con conexion.
- Lo enviado se borra de la caja a los 30 dias; lo pendiente y lo rechazado
  nunca se borran solos.
- Un error de la nube al subir no frena la carta ni las personas: se
  reintenta la subida en la siguiente vuelta.
- RNF-004-02 y RNF-004-03 (30 dias sin internet y 50 lotes por segundo)
  quedan sin prueba de carga: se miden en el VPS con la spec 010. La prueba
  de cortes de red (RNF-004-01) si esta automatizada.

## 11. Referencias

- ADR 0002.
