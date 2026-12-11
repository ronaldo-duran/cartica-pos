# 002 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-002-01 | Tablas de la carta y version por comercio | RF-002-01 a RF-002-03, RF-002-05 | Hecha | `tests/Feature/Api/MenuTest.php` |
| T-002-02 | Panel de categorias, productos, adicionales y estaciones | RF-002-01 a RF-002-04 | Hecha | `tests/Feature/Panel/MenuResourcesTest.php` |
| T-002-03 | `GET /api/v1/menu` con contrato y ejemplos | RF-002-06, RF-002-08 | Hecha | `tests/Feature/Api/MenuTest.php` |
| T-002-04 | Esquema 2 de la app con migracion | RF-002-06 | Hecha | `test/data/migration_test.dart` |
| T-002-05 | Aplicar la carta todo o nada y leerla | RF-002-06, RF-002-08, CA-002-02 | Hecha | `test/features/menu_repository_test.dart` |
| T-002-06 | Sincronizar al arrancar y cada minuto | RF-002-07, CA-002-01 | Hecha | `test/features/menu_sync_test.dart`, `test/features/sync_loop_test.dart` |
| T-002-07 | Agotado sin internet con evento | RF-002-09, CA-002-03 | Hecha (la nube lo aplica con la spec 004) | `test/ui/flow_test.dart` |
| T-002-08 | Pruebas de dinero entero en los dos lados | RNF-002-02 | Hecha | `ConventionsTest`, `test/architecture_test.dart` |
| T-002-09 | Importar la carta de Cartica | RF-002-10, RF-002-11 | Pasa a la spec 008 | |
