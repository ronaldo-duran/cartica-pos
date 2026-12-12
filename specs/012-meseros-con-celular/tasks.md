# 012 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-012-01 | Rol mesero en la nube y en la caja | RF-012-01 | Hecha | `cloud/tests/Feature/Sync/OrderEventsTest.php`, `app/test/features/lan_test.dart` |
| T-012-02 | Modo mesero: emparejar y PIN | RF-012-02 | Hecha | `app/test/ui/waiter_flow_test.dart` |
| T-012-03 | Plano, abrir o seguir una mesa, agregar y enviar | RF-012-03, CA-012-01 | Hecha | `waiter_flow_test.dart`, `lan_test.dart` |
| T-012-04 | Quitar sin enviar; lo enviado solo la caja | RF-012-04 | Hecha | `lan_test.dart` |
| T-012-05 | Cuenta pedida con precuenta | RF-012-05, CA-012-02 | Hecha | `waiter_flow_test.dart`, `app/test/ui/floor_flow_test.dart`, `OrderEventsTest.php` |
| T-012-06 | La caja ve quien tomo el pedido y cobra | RF-012-06 | Hecha | `floor_flow_test.dart` |
| T-012-07 | Cambiar de mesa | RF-012-07 | Hecha | `lan_test.dart`, `floor_flow_test.dart` |
| T-012-08 | Sin conexion con la caja | RF-012-08, CA-012-03 | Hecha | `waiter_flow_test.dart` |
| T-012-09 | Pantalla de 360 px con una mano | RNF-012-01 | Hecha | `waiter_flow_test.dart` |
| T-012-10 | Estado al dia en menos de 3 segundos | RNF-012-02 | Hecha (consulta cada 2 s) | `waiter_flow_test.dart` |
| T-012-11 | Probar con los meseros del piloto | Todas | Pendiente (Ronaldo y el piloto) | |
