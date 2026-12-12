# 011 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-011-01 | Modo principal con direccion y codigo | RF-011-01 | Hecha | `app/test/ui/waiter_flow_test.dart` |
| T-011-02 | Emparejar, listar y quitar equipos | RF-011-02, CA-011-02, RNF-011-02 | Hecha | `app/test/features/lan_test.dart`, `waiter_flow_test.dart` |
| T-011-03 | Llave y PIN en cada peticion, permisos por rol | RF-011-03 | Hecha | `lan_test.dart` |
| T-011-04 | Carta, plano y estado de las mesas para los equipos | RF-011-04 | Hecha | `lan_test.dart` |
| T-011-05 | Pedidos de los equipos como eventos de la caja con comanda por estacion | RF-011-05, CA-011-01 | Hecha | `lan_test.dart` |
| T-011-06 | Ordenes en fila y mesa ocupada devuelve su pedido | RF-011-06 | Hecha | `lan_test.dart` |
| T-011-07 | Conectados y aviso de impresora | RF-011-07 | Hecha | `waiter_flow_test.dart` |
| T-011-08 | Sin internet, solo red local | RNF-011-01 | Hecha | `lan_test.dart` (servidor real en el puerto local) |
| T-011-09 | Diez celulares a la vez en menos de 300 ms | RNF-011-03 | Pendiente (prueba en el local del piloto) | |
