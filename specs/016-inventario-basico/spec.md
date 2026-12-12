# 016 · Inventario basico

- **Estado:** Aprobada (Ronaldo la pidio el 2026-12-11)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-11
- **Depende de:** 002, 003, 004, 007

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El dueno lleva en el panel las existencias de sus insumos (pan, carne,
gaseosas). Cada venta descuenta lo que dice la receta del producto, las
compras suman, los conteos fisicos corrigen, y cuando un insumo se acaba sus
productos se marcan agotados solos.

## 2. Objetivos

- Al final del dia el dueno sabe cuanto le queda de cada insumo.
- Un producto se marca agotado en la caja cuando se acaba uno de sus
  insumos, en menos de 2 minutos si la caja tiene internet.

### Fuera de alcance

- Costos, margen y valorizacion del inventario.
- Ordenes de compra a proveedores y cuentas por pagar.
- Varias bodegas.
- Descontar inventario sin internet en la caja: se descuenta en la nube
  cuando llegan las ventas.

## 3. Historias de usuario

### HU-016-01 · Saber cuanto queda

Como **dueno** quiero saber cuanto me queda de cada insumo.

### HU-016-02 · Registrar compras

Como **dueno** quiero registrar lo que compro para que el inventario suba.

### HU-016-03 · Agotar solo

Como **dueno** quiero que un producto se agote solo cuando se acaba su
insumo.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-016-01 | El dueno crea insumos con nombre, unidad (unidad, gramo, mililitro), existencia minima y si agota productos al llegar a cero. | HU-016-01 | Alta |
| RF-016-02 | Cada producto puede tener receta: insumos y cantidades por unidad vendida. Un adicional tambien puede tener receta (por ejemplo, "queso extra" usa 30 g de queso). | HU-016-01 | Alta |
| RF-016-03 | Cada pedido cobrado descuenta su receta una vez, al llegar a la nube. Un pedido anulado o un item quitado antes de cobrar no descuenta. | HU-016-01 | Alta |
| RF-016-04 | El dueno registra entradas (compras, con proveedor y nota opcionales), salidas (merma, con motivo) y conteos fisicos (fija la existencia y deja la diferencia como ajuste). | HU-016-02 | Alta |
| RF-016-05 | Todo cambio de existencia es un movimiento que no se edita ni se borra; la existencia es la suma de sus movimientos. | HU-016-01 | Alta |
| RF-016-06 | Cuando un insumo que agota llega a cero o menos, sus productos se marcan agotados; cuando vuelve a tener existencia, se marcan disponibles, salvo los que el personal agoto a mano. | HU-016-03 | Alta |
| RF-016-07 | El panel muestra existencias con aviso de los que estan bajo el minimo, y el historial de movimientos por insumo con filtro de fechas y CSV. | HU-016-01 | Alta |
| RF-016-08 | Un producto sin receta no toca el inventario. | HU-016-01 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-016-01 | Cantidades en enteros de la unidad del insumo (gramos, mililitros o unidades), sin decimales. | Prueba |
| RNF-016-02 | Procesar dos veces el mismo pedido cobrado no descuenta dos veces. | Prueba |

## 6. Modelo conceptual

- **Insumo**: nombre, unidad, minimo, agota productos, existencia (suma).
- **Receta**: producto u opcion de adicional, insumo, cantidad.
- **Movimiento**: insumo, tipo (venta, compra, merma, ajuste), cantidad con
  signo, pedido o nota, quien, cuando.

## 7. Criterios de aceptacion

### CA-016-01 · Venta descuenta (RF-016-03)

- **Dado** 10 panes y la hamburguesa con receta de 1 pan
- **Cuando** se cobra un pedido con 3 hamburguesas
- **Entonces** quedan 7 panes y hay un movimiento de venta de -3.

### CA-016-02 · Se agota sola (RF-016-06)

- **Dado** 1 pan y la hamburguesa disponible
- **Cuando** se cobra un pedido con 1 hamburguesa
- **Entonces** la hamburguesa queda agotada y la caja la ve agotada en la
  siguiente vuelta de la carta.

## 8. Consideraciones de seguridad y privacidad

- Solo el dueno ve y cambia el inventario. Aislamiento por comercio.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-016-01 | ¿El piloto necesita inventario o solo vender? | Ronaldo | Resuelta 2026-12-11: lo pidio |
| PA-016-02 | ¿Insumos con recetas o solo productos terminados? | Ronaldo | Resuelta 2026-12-11 (recomendado): insumos con receta simple; un producto que se vende tal cual es su propio insumo con receta de 1 |

## 10. Referencias

- Specs 002, 003, 004, 007.
