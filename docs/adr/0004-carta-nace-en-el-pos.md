# 0004. Con el POS conectado, la carta nace en el POS y se publica en Cartica

- **Estado:** aceptada
- **Fecha:** 2026-11-20
- **Decide:** Ronaldo Duran

## Contexto

Un comercio puede usar solo el POS, solo Cartica o los dos. Si los dos editan
la carta, hay dos copias de la verdad y conflictos.

## Decision

- Con el POS conectado, el POS es la fuente de la verdad de categorias,
  productos, precios, adicionales, agotados y dias de venta.
- **La nube del POS** publica la carta en Cartica por una API de servidor a
  servidor, con un token por comercio que se crea en el panel de Cartica. La
  app de la caja nunca habla con Cartica.
- Al conectar por primera vez, el POS importa la carta que el comercio ya
  tenia en Cartica.
- En Cartica, lo que viene del POS queda de solo lectura. Lo que es solo de
  Cartica (perfil, horario, colores, redes, QR, televisor, vitrina, plan)
  sigue editandose alli.
- Los cambios del lado de Cartica (API, `external_id`, bloqueo en el panel) van
  con su propia spec y ADR en `cartica-online`.

## Consecuencias

- Un solo lugar para editar la carta, sin conflictos.
- Cartica sigue funcionando para quien no usa el POS.
- Queda por decidir donde se suben las fotos de producto (pregunta abierta
  PA-002-01 de la spec 002).

## Alternativas consideradas

- **La carta nace en Cartica y el POS la lee.** Mas facil al principio, pero
  deja al POS dependiendo de Cartica.
- **Edicion en los dos con sincronizacion.** La mas flexible y la mas cara de
  construir y mantener.
