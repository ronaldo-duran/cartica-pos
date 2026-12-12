# 012 · Meseros con celular

- **Estado:** Implementada (falta probarla en el local del piloto)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-11
- **Depende de:** 003, 005, 011, 017

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

Los meseros toman el pedido en la mesa desde un celular Android con la misma
app, en modo mesero. El pedido viaja a la caja principal por el wifi del
local, las comandas salen en la impresora de cada estacion, y la cuenta la
puede pedir el mesero o la caja; la caja la ve y cobra.

## 2. Objetivos

- Un mesero toma y envia un pedido de mesa de 4 productos en menos de 30
  segundos.
- Dos meseros no pueden abrir dos pedidos para la misma mesa.

### Fuera de alcance

- Cobrar desde el celular del mesero: cobra la caja principal.
- Celulares con iOS.
- Dividir la cuenta entre varios.

## 3. Historias de usuario

### HU-012-01 · Tomar el pedido en la mesa

Como **mesero** quiero tomar el pedido en la mesa y que llegue a cocina.

### HU-012-02 · Pedir la cuenta

Como **mesero** quiero pedir la cuenta de una mesa para que la caja la tenga
lista o imprimirla para el cliente.

### HU-012-03 · Cobrar lo que tomaron los meseros

Como **cajero** quiero ver y cobrar los pedidos que tomaron los meseros.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-012-01 | Existe el rol **Mesero**: toma pedidos, envia comandas y pide la cuenta; no cobra, no anula pedidos cobrados ni abre o cierra caja. | HU-012-01 | Alta |
| RF-012-02 | La app tiene un modo mesero: se empareja con la caja principal (spec 011) y cada mesero entra con su PIN. | HU-012-01 | Alta |
| RF-012-03 | El mesero ve el plano (spec 017) o la lista de mesas con su estado, abre una mesa libre o sigue una ocupada, agrega productos con adicionales y notas, y envia la tanda a cocina. | HU-012-01 | Alta |
| RF-012-04 | Un item ya enviado solo lo puede quitar el dueno o el cajero, con motivo (spec 003). El mesero puede quitar lo que aun no ha enviado. | HU-012-01 | Alta |
| RF-012-05 | El mesero o el cajero pide la cuenta: el pedido queda en estado "cuenta pedida" y se imprime la precuenta en la impresora de la caja. Se puede seguir agregando; si se agrega, la cuenta pedida se quita. | HU-012-02 | Alta |
| RF-012-06 | La caja principal ve todos los pedidos con el nombre de quien los tomo y cobra cualquiera como en la spec 003. | HU-012-03 | Alta |
| RF-012-07 | El mesero puede pasar un pedido a otra mesa libre. | HU-012-01 | Media |
| RF-012-08 | Si se pierde la conexion con la caja principal, el celular lo dice claro y no da por enviado nada que la caja no haya confirmado. | HU-012-01 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-012-01 | La pantalla del mesero se usa con una mano en un celular de 360 px. | Prueba de widget |
| RNF-012-02 | El estado de las mesas en el celular se actualiza en menos de 3 segundos. | Prueba |

## 6. Modelo conceptual

- **Rol Mesero** en el personal.
- Evento nuevo `order.bill_requested` (con quien la pidio) y
  `order.table_changed`.

## 7. Criterios de aceptacion

### CA-012-01 · Mesa ocupada (RF-012-03)

- **Dado** que el mesero A abrio la mesa 4
- **Cuando** el mesero B toca la mesa 4
- **Entonces** B ve el pedido de A y agrega sobre el mismo.

### CA-012-02 · Cuenta pedida (RF-012-05)

- **Dado** la mesa 4 con productos enviados
- **Cuando** el mesero pide la cuenta
- **Entonces** sale la precuenta en la impresora de la caja, la mesa queda
  en "cuenta pedida" en la caja y en los celulares, y el cajero la cobra.

### CA-012-03 · Sin caja (RF-012-08)

- **Dado** que la caja principal no responde
- **Cuando** el mesero envia
- **Entonces** el celular muestra "Sin conexion con la caja" y el pedido no
  aparece como enviado.

## 8. Consideraciones de seguridad y privacidad

- El PIN del mesero se valida en la caja principal con los mismos bloqueos
  por intentos que en la caja.
- El celular del mesero no guarda ventas: todo vive en la caja principal.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-012-01 | ¿Los meseros usan su propio celular o equipos del comercio? | Ronaldo | Resuelta 2026-12-11 (recomendado): cualquiera con Android 8 o mas; el emparejamiento se puede quitar cuando un mesero se va |
| PA-012-02 | Sin internet, ¿depende de la caja principal? | Ronaldo | Resuelta 2026-12-11: si, por la red local (ADR 0011) |
| PA-012-03 | ¿La cuenta la genera la caja o el mesero? | Ronaldo | Resuelta 2026-12-11: los dos; la caja siempre la ve y cobra |

## 10. Cambios al implementar

- El celular solo maneja pedidos de **mesa**: mostrador, para llevar y
  domicilio siguen en la caja.
- La precuenta sale en las impresoras marcadas para tickets, con el titulo
  "PRECUENTA" y sin abrir el cajon. Pedirla otra vez desde la caja la
  reimprime sin crear otro evento.
- En la caja, "Pedir cuenta" y "Cambiar mesa" estan arriba en el pedido de
  mesa. El plano pinta la mesa con cuenta pedida en otro color y muestra
  quien la tomo.
- Un mesero que entra con su PIN en la caja principal (no en el celular) no
  abre turno ni cobra: ve el aviso de que su rol no maneja turnos.
- La sesion del mesero vence a las 12 horas o al reiniciar la caja
  principal: el celular vuelve a pedir el PIN.

## 11. Referencias

- Specs 003, 005, 011, 017. ADR 0011.
