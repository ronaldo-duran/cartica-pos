# 006 · Turnos, anulaciones y cierre de caja

- **Estado:** Implementada en parte (anulaciones y mesas abiertas llegan con la spec 003)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001, 004, ADR 0002

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El control del dinero: abrir la caja con una base, registrar entradas y
salidas de efectivo, anular con motivo sin borrar la historia y cerrar
contando el efectivo, con el cuadre por medio de pago. Es lo que le da
confianza al dueno.

## 2. Objetivos

- Un cierre de caja toma menos de 2 minutos.
- Toda diferencia de caja queda explicada por eventos con autor.
- Nada se borra: cada correccion es un evento con motivo.

### Fuera de alcance

- Arqueos parciales durante el turno (se puede agregar despues).
- Varios cajeros en la misma caja a la vez con cuadres separados.
- Contabilidad (spec 015 y producto contable aparte).

## 3. Historias de usuario

### HU-006-01 · Abrir caja

Como **cajero** quiero abrir caja con la base en efectivo para empezar el
turno.

### HU-006-02 · Entradas y salidas de efectivo

Como **cajero** quiero registrar un pago a un proveedor o un retiro del dueno
para que el cierre cuadre.

### HU-006-03 · Anular

Como **cajero** quiero anular un pedido o un item con un motivo para corregir
un error.

### HU-006-04 · Cerrar caja

Como **cajero** quiero cerrar contando el efectivo y ver la diferencia para
entregar el turno.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-006-01 | Para vender hace falta un turno abierto en la caja, con base en efectivo (puede ser cero). | HU-006-01 | Alta |
| RF-006-02 | Solo hay un turno abierto por caja; se abre y se cierra con PIN. | HU-006-01 | Alta |
| RF-006-03 | El cajero registra salidas (pago a proveedor, retiro) y entradas de efectivo con valor y motivo. | HU-006-02 | Alta |
| RF-006-04 | Anular un pedido cobrado o un item ya enviado a cocina exige motivo y rol autorizado; queda como evento y nunca borra lo anterior. | HU-006-03 | Alta |
| RF-006-05 | Quitar un item que todavia no salio en comanda no exige motivo. | HU-006-03 | Media |
| RF-006-06 | El cierre pide el efectivo contado (con ayuda por denominaciones opcional) y muestra por medio de pago: esperado, contado y diferencia. | HU-006-04 | Alta |
| RF-006-07 | El efectivo esperado es la base mas las ventas en efectivo mas las entradas menos las salidas (las vueltas ya estan descontadas de cada venta). | HU-006-04 | Alta |
| RF-006-08 | No se puede cerrar con mesas abiertas sin decidir que hacer con ellas: cobrarlas o pasarlas al siguiente turno. | HU-006-04 | Alta |
| RF-006-09 | El cierre imprime un resumen y queda como evento; un turno cerrado no se reabre. | HU-006-04 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-006-01 | El cuadre se calcula a partir de los eventos, nunca de un total guardado aparte. | Prueba unitaria y de arquitectura |
| RNF-006-02 | Todo el flujo funciona sin internet. | Prueba |

## 6. Modelo conceptual

- **Turno**: caja, quien abre, base, quien cierra, contado, diferencias.
- **Movimiento de efectivo**: entrada o salida con motivo.
- **Anulacion**: evento sobre un pedido o un item, con motivo y autor.

## 7. Criterios de aceptacion

### CA-006-01 · Cuadre (RF-006-06, RF-006-07)

- **Dado** un turno con base de 50.000, ventas en efectivo por 120.000, en
  transferencia por 80.000 y una salida de 10.000 a un proveedor
- **Cuando** el cajero cierra contando 158.000 en efectivo
- **Entonces** el cierre muestra esperado 160.000, contado 158.000, diferencia
  de -2.000 en efectivo, y 80.000 en transferencia.

### CA-006-02 · Anulacion sin borrar (RF-006-04)

- **Dado** un pedido cobrado en efectivo por 25.000
- **Cuando** el cajero lo anula con el motivo "cliente se fue"
- **Entonces** el pedido aparece anulado con autor y motivo, no suma en las
  ventas y el efectivo esperado baja en 25.000.

### CA-006-03 · Mesas abiertas al cerrar (RF-006-08)

- **Dado** una mesa abierta
- **Cuando** el cajero intenta cerrar el turno
- **Entonces** la caja pide cobrarla o pasarla al siguiente turno.

## 8. Consideraciones de seguridad y privacidad

- Anulaciones, descuentos y movimientos de efectivo quedan con autor; el panel
  los muestra juntos para detectar abusos (spec 007).

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-006-01 | ¿Que roles pueden anular? Se propone dueno siempre y cajero solo antes de cobrar. | Ronaldo | Resuelta 2026-12-11 (recomendado): dueno siempre; cajero solo antes de cobrar |
| PA-006-02 | ¿El turno es por caja o por cajero? Se propone por caja. | Ronaldo, con el piloto | Resuelta 2026-12-11 (recomendado): por caja |

## 10. Cambios al implementar

- Anular (RF-006-04, RF-006-05) y no cerrar con mesas abiertas (RF-006-08)
  necesitan pedidos: se construyen en la spec 003. La caja ya deja el punto
  de conexion (`SalesLedger`) y el cierre ya se bloquea si hay pedidos
  abiertos.
- Abren y cierran turno el dueno y el cajero; la cocina no. El PIN es el de
  la sesion: quien entro con su PIN es quien abre o cierra.
- La ayuda por denominaciones (RF-006-06, opcional) queda para despues.
- Transferencias y datafono se proponen en el cierre igual a lo esperado,
  porque se verifican contra el extracto; el cajero los corrige si no
  cuadran.
- Imprimir el resumen (RF-006-09) llega con la spec 005. El cierre ya queda
  como evento y el panel lo muestra.
- La nube recalcula lo esperado desde los hechos y solo guarda lo contado
  (RNF-006-01).

## 11. Referencias

- Constitucion, principio 2. ADR 0002.
