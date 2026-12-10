# 0002. Cada caja vende sola y sincroniza eventos que solo se agregan

- **Estado:** propuesta
- **Fecha:** 2026-12-09
- **Decide:** Ronaldo Duran

## Contexto

El primer comercio interesado necesita seguir vendiendo cuando se cae el
internet. En la zona, las caidas de minutos u horas son comunes. Un POS que
depende de la red deja al comercio sin vender.

## Decision

1. **Cada dispositivo vende solo.** La app guarda en SQLite la carta vigente,
   la caja abierta y las ventas. La red solo se usa para sincronizar.
2. **Las ventas son eventos inmutables** (pedido creado, item agregado, pago,
   anulacion, apertura y cierre de caja). Cada uno lleva un ULID creado en el
   dispositivo, el dispositivo, el usuario y la hora del dispositivo.
3. **Bandeja de salida.** Los eventos se encolan y se suben en orden cuando
   hay conexion. La nube los acepta de forma idempotente por su ULID: subir
   dos veces no duplica.
4. **La carta baja por versiones.** Cada cambio de la carta en la nube sube un
   numero de version. La app pide "lo que cambio desde la version N".
5. **Offline solo se cambia agotado o disponible.** Va como evento y, al
   sincronizar, gana el mas reciente por hora de la nube al recibirlo. Precios
   y productos se editan solo en la nube.
6. **Numeros por caja.** El numero visible del pedido lleva el prefijo de la
   caja (`C1-0042`). La caja es dueña de su secuencia.
7. **La caja se cierra por dispositivo y por turno.** El cuadre usa solo los
   eventos de esa caja.
8. **Varias pantallas sin internet** (caja que manda a una pantalla de cocina)
   exigen que una caja haga de principal en el wifi del local. Va en una fase
   posterior, con su propio ADR. Mientras tanto, sin internet la comanda sale
   impresa desde la misma caja.

## Consecuencias

### A favor

- Sin conflictos que resolver en las ventas: los eventos solo se agregan.
- El mismo modelo sirve para el comercio que siempre esta en linea: nunca
  acumula pendientes.
- Deja lista la contingencia de la facturacion electronica, que tambien es
  "emitir sin red y reportar despues".

### En contra

- El reloj del dispositivo puede estar mal. Se guardan las dos horas (la del
  dispositivo y la de recepcion en la nube) y la nube alerta si difieren mucho.
- Un dispositivo perdido antes de sincronizar pierde sus ventas pendientes. La
  app avisa cuando lleva mucho tiempo sin sincronizar.
- Dos cajas offline pueden vender el ultimo de un producto. Se acepta: el POS
  no maneja inventario en la fase 1.

## Alternativas consideradas

- **Base compartida con resolucion de conflictos (CRDT o "gana el ultimo" en
  todo).** Mas flexible y mucho mas dificil de probar. Descartada.
- **Nodo local en un PC del comercio que sirve a todos.** Obliga a tener un PC
  encendido y no cubre al comercio de un solo celular. Se retoma solo para la
  coordinacion de varias pantallas sin internet.
