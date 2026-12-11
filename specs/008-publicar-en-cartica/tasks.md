# 008 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-008-01 | Conexion con token cifrado y verificado | RF-008-01, RNF-008-01 | Hecha | `cloud/tests/Feature/Cartica/CarticaTest.php` |
| T-008-02 | Traer la carta de Cartica o reemplazarla | RF-008-02, RF-002-10, RF-002-11 | Hecha | `CarticaTest.php` |
| T-008-03 | Publicar la carta completa con version y `external_id` | RF-008-03, RF-008-05 | Hecha | `CarticaTest.php`, `examples/cartica-menu-publish.json` |
| T-008-04 | Agotados al instante desde la caja y el panel | RF-008-04, CA-008-01 | Hecha | `CarticaTest.php` |
| T-008-05 | Reintentos y error visible en el panel | RF-008-06, CA-008-02 | Hecha | `CarticaTest.php` |
| T-008-06 | Desconectar y liberar la carta | RF-008-07 | Hecha | `CarticaTest.php` |
| T-008-07 | Aviso de tope del plan | RF-008-08 | Hecha | `CarticaTest.php` |
| T-008-08 | Publicacion solo en cola | RNF-008-02 | Hecha | `cloud/tests/Arch/ArchTest.php` |
| T-008-09 | Fotos de producto y logo | PA-002-01, PA-008-01 | Hecha | `cloud/tests/Feature/Photos/PhotoStoreTest.php` |
| T-008-10 | Contrato versionado | RNF-008-03 | Hecha | `docs/contracts/cartica-v1.md` |
| T-008-11 | API de integracion en Cartica | RNF-008-03 | Pendiente (spec nueva en `cartica-online`) | |
| T-008-12 | Probar con Cartica real y el comercio piloto | CA-008-01, CA-008-02 | Pendiente (depende de T-008-11) | |
