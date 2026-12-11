# 003 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. App

- Esquema 5: `orders`, `order_items` y `payments`. Los items guardan nombre,
  precio y adicionales del momento.
- `order_math.dart`: funciones puras para linea, descuento, total, reparto
  del cobro (`Settlement`) y numero visible.
- `OrderRepository`: crear, agregar, quitar o anular item, enviar tanda,
  descuento, cobrar, anular pedido y pasar al siguiente turno. Cada paso con
  su evento en la misma transaccion.
- `OrderSalesLedger` conecta los pagos al cuadre del turno (spec 006) y
  adopta los pedidos pasados al abrir turno.
- Pantallas: nuevo pedido, pedido (carta y cuenta), dialogo de adicionales,
  cobro con vueltas y cobrados del turno.

## 2. Nube

- Tablas `orders`, `order_items` y `payments` llenadas por ocho
  manejadores. La nube recalcula el valor de cada linea, exige que los pagos
  sumen el total y revisa el rol del dueno en descuentos y anulaciones de
  cobrados.
- `SalesByMethod` alimenta el cuadre sin pedidos anulados.
- Panel: Pedidos (lista y detalle con items, pagos, descuento y anulacion).

## 3. Pruebas

| Capa | Que |
| --- | --- |
| App unitarias | totales con 2.000 combinaciones al azar, pago mixto, numeracion |
| App repositorio | CA-003-01 a CA-003-04, CA-006-02, descuentos, domicilio, mesas, turno, roles |
| App widgets | mesa completa con descuento, cobro y anulacion; domicilio y cierre con mesa abierta |
| Nube | eventos de pedido, cuadre, rechazos, aislamiento entre cajas, panel |
