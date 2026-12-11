# 006 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado en parte
- **Fecha:** 2026-12-11

## 1. App

- Esquema 4: tablas `shifts` y `cash_movements`. Son hechos: un movimiento
  no se edita; el turno solo recibe su cierre.
- `ShiftRepository`: abrir, mover efectivo, cuadre y cerrar, cada uno con su
  evento (`shift.opened`, `cash.moved`, `shift.closed`) en la misma
  transaccion. El cuadre suma los hechos cada vez.
- `SalesLedger`: de donde salen las ventas y los pedidos abiertos. Hoy
  `NoSales`; la spec 003 lo conecta a pedidos y pagos.
- Pantallas: panel de turno en el inicio, movimiento de efectivo y cierre
  con esperado, contado y diferencia.

## 2. Nube

- Tablas `shifts` y `cash_movements` llenadas por los manejadores de los
  tres eventos.
- `ShiftLedger` calcula el cuadre con la misma formula que la caja.
- Panel: Turnos (lista con diferencia en efectivo y detalle con cuadre por
  medio y movimientos).

## 3. Pruebas

| Capa | Que |
| --- | --- |
| App | cuadre CA-006-01, un turno por caja, roles, validaciones, pedidos abiertos bloquean el cierre, flujo completo en widgets |
| Nube | eventos de turno, rechazos, validaciones, cuadre, panel y aislamiento |
