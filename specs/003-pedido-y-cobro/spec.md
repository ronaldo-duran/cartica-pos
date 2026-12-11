# 003 · Pedido y cobro en la caja

- **Estado:** Implementada (RNF-003-01 sin medir en un equipo real)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001, 002, 006 (caja abierta), ADR 0002

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El corazon del POS: el cajero arma un pedido para mesa, mostrador, para
llevar o domicilio, lo cobra con uno o varios medios de pago y lo entrega.
Todo funciona igual con o sin internet.

## 2. Objetivos

- Un pedido de 3 productos con adicionales se arma y se cobra en menos de 20
  segundos.
- Dos cajas sin internet nunca repiten un numero de pedido.
- Ningun pedido se pierde si la app se cierra a la mitad.

### Fuera de alcance

- Division de cuentas entre varias personas.
- Descuentos por cupon y precios especiales; en la fase 1 solo un descuento
  manual con motivo (RF-003-09).
- Propina (pregunta abierta PA-003-01).
- Datafono integrado y pasarelas (spec 014).

## 3. Historias de usuario

### HU-003-01 · Armar un pedido

Como **cajero** quiero armar un pedido con productos, cantidades, adicionales
y notas para atender rapido.

### HU-003-02 · Pedido abierto en una mesa

Como **cajero** quiero dejar abierto el pedido de una mesa y agregarle cosas
despues, hasta que pidan la cuenta.

### HU-003-03 · Cobrar

Como **cajero** quiero cobrar en efectivo, transferencia, datafono o una
mezcla, y saber cuanto devolver.

### HU-003-04 · Domicilio

Como **cajero** quiero anotar nombre, telefono y direccion en un domicilio
para que el domiciliario sepa a donde ir.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-003-01 | El pedido tiene un tipo: mesa (con numero), mostrador, para llevar o domicilio. | HU-003-01 | Alta |
| RF-003-02 | El cajero agrega productos con cantidad, adicionales y una nota por item; la caja valida el minimo y el maximo de cada grupo. | HU-003-01 | Alta |
| RF-003-03 | El total se calcula en la caja en pesos enteros: precio del producto mas adicionales, por cantidad. | HU-003-01 | Alta |
| RF-003-04 | Cada pedido recibe al crearse un numero visible con el prefijo de la caja y una secuencia propia (`C1-0042`) que no se reinicia. | HU-003-01 | Alta |
| RF-003-05 | Un pedido de mesa queda abierto; se le pueden agregar items y cada tanda nueva sale como comanda aparte (spec 005). | HU-003-02 | Alta |
| RF-003-06 | La caja muestra las mesas con pedido abierto y su total. | HU-003-02 | Alta |
| RF-003-07 | El cobro acepta efectivo, transferencia y datafono externo, solos o combinados, hasta cubrir el total; con efectivo calcula las vueltas. | HU-003-03 | Alta |
| RF-003-08 | Un pedido a domicilio pide nombre, telefono y direccion, y admite un valor de domicilio que se suma al total. | HU-003-04 | Alta |
| RF-003-09 | El cajero puede aplicar un descuento manual en pesos o en porcentaje con motivo, si su rol lo permite. | HU-003-03 | Media |
| RF-003-10 | Cada paso (crear, agregar item, quitar item antes de enviar, cobrar) se guarda como evento en la caja en el momento, antes de mostrar el resultado. | HU-003-01 | Alta |
| RF-003-11 | Si la app se cierra, al abrir recupera los pedidos abiertos tal como estaban. | HU-003-02 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-003-01 | Agregar un producto responde en menos de 100 ms en un Android de gama baja (3 GB de RAM). | Prueba en dispositivo |
| RNF-003-02 | Botones de al menos 48 x 48 dp y textos legibles a un brazo de distancia. | Revision de diseno |
| RNF-003-03 | El calculo del total esta cubierto por pruebas de propiedades (cualquier combinacion da un entero no negativo). | Pruebas |

## 6. Modelo conceptual

- **Pedido**: tipo, numero visible, caja, turno, usuario, items, pagos.
- **Item**: producto (con nombre y precio de ese momento), cantidad,
  adicionales elegidos, nota, estacion.
- **Pago**: medio y valor. La suma de pagos cubre el total.
- El estado del pedido se deriva de sus eventos: abierto, cobrado, anulado.

## 7. Criterios de aceptacion

### CA-003-01 · Dos cajas offline (RF-003-04)

- **Dado** las cajas `C1` y `C2` sin internet
- **Cuando** cada una crea diez pedidos
- **Entonces** los numeros son `C1-0001` a `C1-0010` y `C2-0001` a `C2-0010`.

### CA-003-02 · Pago mixto (RF-003-07)

- **Dado** un pedido de 38.000
- **Cuando** el cliente paga 20.000 por transferencia y entrega 50.000 en
  efectivo
- **Entonces** la caja registra 20.000 en transferencia, 18.000 en efectivo y
  muestra vueltas de 32.000.

### CA-003-03 · Adicionales validados (RF-003-02)

- **Dado** un producto con el grupo "Salsas" de minimo 1 y maximo 2
- **Cuando** el cajero lo agrega sin salsa o con tres
- **Entonces** la caja no lo agrega y dice por que.

### CA-003-04 · Cierre inesperado (RF-003-10, RF-003-11)

- **Dado** una mesa con tres items agregados
- **Cuando** la app se cierra de golpe y se vuelve a abrir
- **Entonces** la mesa sigue abierta con los tres items.

## 8. Consideraciones de seguridad y privacidad

- Nombre, telefono y direccion del cliente solo en domicilios. Se tratan como
  datos del comercio, con el POS como encargado (constitucion, principio 7).
- El descuento manual queda con autor y motivo.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-003-01 | ¿Propina o servicio voluntario en la fase 1? ¿Con que porcentaje sugerido? | Ronaldo, con el piloto | Resuelta 2026-12-11 (recomendado): sin propina en la fase 1; se agrega si el piloto la pide |
| PA-003-02 | ¿Que roles pueden aplicar descuentos? Se propone solo dueno. | Ronaldo | Resuelta 2026-12-11 (recomendado): solo el dueno. La nube lo revisa otra vez |
| PA-003-03 | ¿El piloto maneja mesas, o solo mostrador y domicilio? | Ronaldo, con el piloto | Resuelta 2026-12-11 por Ronaldo: si, maneja mesas |

## 10. Cambios al implementar

- Cobrar envia a cocina lo que falte, para que un pedido de mostrador no
  necesite dos toques.
- Una mesa no puede tener dos pedidos abiertos a la vez.
- El descuento se guarda en pesos al aplicarlo. La pantalla lo pide en
  porcentaje; el modelo y el evento aceptan tambien un valor en pesos.
- La pantalla del pedido muestra la carta y la cuenta lado a lado desde
  700 px de ancho (PC y tablet) y una sobre otra en el celular. Los botones
  de producto miden 96 x 56.
- Las anulaciones de la spec 006 (RF-006-04, RF-006-05, CA-006-02) y pasar
  mesas al siguiente turno (RF-006-08) se construyen aqui.
- RNF-003-01 (menos de 100 ms en un Android de gama baja) queda por medir en
  el equipo del piloto.

## 11. Referencias

- ADR 0002, principios 1 y 2 de la constitucion.
