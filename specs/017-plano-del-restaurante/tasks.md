# 017 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-017-01 | Tablas de salones, mesas y elementos | RF-017-01, RF-017-02 | Hecha | `cloud/tests/Feature/Floor/FloorPlanTest.php` |
| T-017-02 | Guardar el plano entero y validado | RF-017-02, RF-017-03, RNF-017-02 | Hecha | `FloorPlanTest.php` |
| T-017-03 | Editor del panel | RF-017-01, RF-017-02 | Hecha | `FloorPlanTest.php` (pagina y guardado) |
| T-017-04 | Plano en la carta de la caja | RF-017-04, CA-017-01 | Hecha | `cloud/tests/Feature/Api/MenuTest.php`, `app/test/features/menu_repository_test.dart` |
| T-017-05 | Plano en la caja con estado de cada mesa | RF-017-05, CA-017-02, RNF-017-01 | Hecha | `app/test/ui/floor_flow_test.dart` |
| T-017-06 | Sin plano se escribe la mesa | RF-017-06 | Hecha | `floor_flow_test.dart` |
| T-017-07 | Probar el editor con el dueno del piloto | RF-017-01 | Pendiente (Ronaldo) | |
