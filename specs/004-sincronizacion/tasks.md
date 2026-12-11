# 004 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-004-01 | Tablas de eventos y rechazados, eventos inmutables | RF-004-01, RF-004-04 | Hecha | `tests/Feature/Sync/ProductAvailabilityTest.php` |
| T-004-02 | `POST /api/v1/events` con estado por evento | RF-004-03 a RF-004-06 | Hecha | `tests/Feature/Api/EventsTest.php` |
| T-004-03 | Version minima de la app | RF-004-09 | Hecha | `EventsTest`, `test/features/sync_service_test.dart` |
| T-004-04 | Manejador del agotado | RF-002-09 | Hecha | `ProductAvailabilityTest` |
| T-004-05 | Panel: actividad, rechazados y cajas atrasadas | RF-004-06, RF-004-08 | Hecha | `tests/Feature/Panel/SyncPanelTest.php` |
| T-004-06 | Bandeja de salida con cuarentena (esquema 3) | RF-004-02, RF-004-06 | Hecha | `test/features/outbox_uploader_test.dart`, `test/data/migration_test.dart` |
| T-004-07 | Subida por lotes sin perder ni duplicar | RF-004-03, RNF-004-01 | Hecha | `outbox_uploader_test.dart` |
| T-004-08 | Reintentos con espera creciente y subida inmediata | RF-004-10 | Hecha | `test/features/sync_loop_test.dart` |
| T-004-09 | Barra de estado y aviso de 24 horas | RF-004-07, RF-004-08 | Hecha | `test/features/sync_status_test.dart` |
| T-004-10 | Contrato de eventos | RNF-004-04 | Hecha | `docs/contracts/api-v1.md` |
| T-004-11 | Pruebas de carga | RNF-004-02, RNF-004-03 | Pendiente para la spec 010 (VPS) | |
