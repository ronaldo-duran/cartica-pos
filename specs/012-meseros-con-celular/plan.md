# 012 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- Rol `waiter` ("Mesero") en `StaffRole`: aparece solo en el panel de
  Personas.
- Columna `orders.bill_requested_at` y eventos `order.bill_requested` y
  `order.table_changed`. `order.item_added` quita la cuenta pedida.

## 2. Caja (Flutter)

- `canTakeOrders`: dueno, cajero y mesero toman pedidos; solo dueno y cajero
  cobran, anulan y anulan lo enviado.
- `OrderRepository`: `openTable` (devuelve el pedido si la mesa ya esta
  abierta), `requestBill`, `moveTable` y quien abrio el pedido en
  `OrderView`. Esquema 7 con `orders.bill_requested_at`.
- Precuenta con `PrintService.printPreBill`.
- Modo mesero: boton en la pantalla de vincular, emparejamiento, PIN contra
  la caja principal, plano y pedido de la mesa. La llave se guarda en el
  almacenamiento seguro. Consulta el estado cada 2 segundos y avisa "Sin
  conexion con la caja".
- `LanClient` con tiempo de espera de 5 segundos; nada se muestra como
  hecho si la caja no lo confirma.
