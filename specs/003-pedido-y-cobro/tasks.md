# 003 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-003-01 | Cuentas en pesos enteros | RF-003-03, RNF-003-03 | Hecha | `test/features/order_math_test.dart` |
| T-003-02 | Numeracion por caja | RF-003-04, CA-003-01 | Hecha | `test/features/order_repository_test.dart` |
| T-003-03 | Pedido con tipos, items, adicionales y notas | RF-003-01, RF-003-02, CA-003-03 | Hecha | `order_repository_test.dart` |
| T-003-04 | Mesas abiertas y tandas | RF-003-05, RF-003-06 | Hecha | `order_repository_test.dart`, `test/ui/order_flow_test.dart` |
| T-003-05 | Cobro mixto con vueltas | RF-003-07, CA-003-02 | Hecha | `order_math_test.dart`, `order_repository_test.dart` |
| T-003-06 | Domicilio | RF-003-08 | Hecha | `order_repository_test.dart`, `order_flow_test.dart` |
| T-003-07 | Descuento del dueno | RF-003-09 | Hecha | `order_repository_test.dart` |
| T-003-08 | Eventos en el momento y recuperacion | RF-003-10, RF-003-11, CA-003-04 | Hecha | `order_repository_test.dart` |
| T-003-09 | Anulaciones y pasar al siguiente turno | RF-006-04, RF-006-05, RF-006-08, CA-006-02 | Hecha | `order_repository_test.dart`, `tests/Feature/Sync/OrderEventsTest.php` |
| T-003-10 | Pedidos en la nube y panel | RF-003-10 | Hecha | `OrderEventsTest.php` |
| T-003-11 | Medir en Android de gama baja | RNF-003-01 | Pendiente (equipo del piloto) | |
| T-003-12 | Revision de tamanos de boton | RNF-003-02 | Hecha (96 x 56) | Revision |
