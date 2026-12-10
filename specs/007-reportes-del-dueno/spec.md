# 007 · Reportes del dueno

- **Estado:** Borrador
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001, 004, 006

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El dueno ve desde el panel web, sin estar en el local, cuanto vendio, como
le pagaron, que se vendio mas, que se anulo y como cerraron las cajas. Todo
sale de los eventos sincronizados.

## 2. Objetivos

- El dueno responde "cuanto vendi hoy" en menos de 10 segundos desde el
  celular.
- Las cifras del panel coinciden con los cierres de caja, sin diferencias.

### Fuera de alcance

- Reportes contables o tributarios.
- Exportar a programas contables (producto contable aparte).
- Reportes de varios locales.

## 3. Historias de usuario

### HU-007-01 · Ventas del dia

Como **dueno** quiero ver las ventas de hoy y compararlas con otros dias.

### HU-007-02 · Que se vende

Como **dueno** quiero ver los productos mas y menos vendidos para ajustar la
carta.

### HU-007-03 · Control

Como **dueno** quiero ver anulaciones, descuentos, movimientos de efectivo y
diferencias de caja con su autor.

### HU-007-04 · Resumen al cierre

Como **dueno** quiero recibir al cierre un resumen corto para no tener que
entrar al panel.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-007-01 | El panel muestra por dia y por rango: ventas totales, numero de pedidos, ticket promedio y ventas por medio de pago y por tipo de pedido. | HU-007-01 | Alta |
| RF-007-02 | El panel muestra ventas por hora del dia. | HU-007-01 | Media |
| RF-007-03 | El panel muestra productos y adicionales ordenados por unidades y por valor vendido. | HU-007-02 | Alta |
| RF-007-04 | El panel lista anulaciones, descuentos y movimientos de efectivo con autor, caja, hora y motivo. | HU-007-03 | Alta |
| RF-007-05 | El panel lista los cierres de caja con esperado, contado y diferencia. | HU-007-03 | Alta |
| RF-007-06 | El panel advierte cuando hay cajas con eventos sin sincronizar en el rango mirado. | HU-007-01 | Alta |
| RF-007-07 | Al cerrar un turno, la nube manda al dueno un resumen corto por correo; por WhatsApp segun PA-007-01. | HU-007-04 | Media |
| RF-007-08 | Los reportes se pueden descargar en CSV. | HU-007-01 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-007-01 | Un reporte de un mes con 5.000 pedidos carga en menos de 2 s. | Prueba de carga |
| RNF-007-02 | El panel se usa bien desde el celular. | Prueba end to end en movil |
| RNF-007-03 | Las fechas se agrupan en la zona horaria del comercio. | Prueba |

## 6. Modelo conceptual

- Los reportes son vistas calculadas sobre los eventos. Pueden usar tablas de
  resumen, siempre reconstruibles desde los eventos.

## 7. Criterios de aceptacion

### CA-007-01 · Coinciden con el cierre (RF-007-01, RF-007-05)

- **Dado** un turno cerrado con 1.250.000 en ventas
- **Cuando** el dueno mira el reporte de ese dia
- **Entonces** ve 1.250.000 y el mismo reparto por medio de pago.

### CA-007-02 · Zona horaria (RNF-007-03)

- **Dado** un pedido cobrado a las 11:30 p. m. hora de Colombia
- **Cuando** el dueno mira el reporte
- **Entonces** el pedido cuenta en ese dia, no en el siguiente.

## 8. Consideraciones de seguridad y privacidad

- Solo el rol dueno ve reportes.
- Los datos de clientes de domicilios no aparecen en los reportes agregados.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-007-01 | ¿El resumen al cierre va por WhatsApp? Exige la API de WhatsApp Business (servicio externo con costo) o un enlace que el dueno abre. | Ronaldo | Abierta |

## 10. Referencias

- Spec 004 (eventos), spec 006 (cierres).
