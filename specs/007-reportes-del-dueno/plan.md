# 007 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- `ReportRange`: dias locales del comercio convertidos a UTC (RNF-007-03).
- `SalesReport`: ventas, pedidos, ticket promedio, por medio de pago, por
  tipo, por hora, productos y adicionales, control desde los eventos,
  cierres con `ShiftLedger` y cajas sin sincronizar. Lee columnas puntuales
  sin hidratar modelos donde hay miles de filas.
- `ReportCsv`: tres descargas en CSV con proteccion contra formulas.
- `App\Filament\Pages\Dashboard`: inicio del panel con filtros y secciones.
- `ShiftClosedSummary`: correo en cola al cerrar un turno, enviado desde el
  manejador de `shift.closed` despues de confirmar la transaccion.
- Migracion 000007: indices para los reportes.

## 2. App

- `ShiftClosing.asText` y el boton "Copiar resumen para WhatsApp" en la
  pantalla de turno cerrado (PA-007-01).

## 3. Pruebas

| Capa | Que |
| --- | --- |
| Nube | CA-007-01 contra el cierre, CA-007-02 a las 11:30 p. m., productos y adicionales sin quitados ni anulados, orden, control, filtro por caja, aviso de cajas sin sincronizar, rango invalido, correo, panel, CSV, aislamiento entre comercios, 5.000 pedidos en menos de 2 s |
| App | resumen copiado al cerrar el turno |
