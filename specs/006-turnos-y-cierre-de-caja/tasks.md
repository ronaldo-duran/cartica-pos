# 006 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-006-01 | Abrir turno con base, uno por caja | RF-006-01, RF-006-02 | Hecha | `test/features/shift_repository_test.dart` |
| T-006-02 | Entradas y salidas con motivo | RF-006-03 | Hecha | `shift_repository_test.dart`, `test/ui/shift_flow_test.dart` |
| T-006-03 | Cierre con cuadre por medio | RF-006-06, RF-006-07, CA-006-01 | Hecha | `shift_repository_test.dart` |
| T-006-04 | Cierre bloqueado con pedidos abiertos | RF-006-08, CA-006-03 | Hecha (con la spec 003) | `shift_repository_test.dart` |
| T-006-05 | Eventos de turno en la nube y panel | RF-006-09, RNF-006-01 | Hecha | `tests/Feature/Sync/ShiftEventsTest.php` |
| T-006-06 | Anulaciones | RF-006-04, RF-006-05, CA-006-02 | Hecha en la spec 003 | `test/features/order_repository_test.dart` |
| T-006-07 | Ayuda por denominaciones | RF-006-06 | Pendiente (opcional) | |
| T-006-08 | Imprimir el resumen | RF-006-09 | Pasa a la spec 005 | |
