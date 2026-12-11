# 001 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

Estado al cerrar la spec. Cada tarea dice donde quedo y como se verifica.

## Nube

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-001-01 | Modelos y migraciones de `merchants`, `users`, `staff_members`, `registers`, `register_link_codes`, `legal_acceptances` con ULID y enums | RF-001-04, RF-001-05, RF-001-07 | Hecha | Pest en SQLite y PostgreSQL |
| T-001-02 | Trait `BelongsToMerchant` y `MerchantScope`, con prueba que obliga a usarlo | RNF-001-01 | Hecha | `tests/Feature/TenancyTest.php` |
| T-001-03 | Filament 5 en `/panel`: registro con aceptacion legal, verificacion de correo, recuperacion | RF-001-01 a RF-001-03 | Hecha | `tests/Feature/Panel/RegistrationTest.php` |
| T-001-04 | Recursos del panel: comercio, personas de caja (PIN nunca visible) y cajas | RF-001-04 a RF-001-07, RF-001-12 | Hecha | `tests/Feature/Panel/*` y `tests/Security/PanelIsolationTest.php` |
| T-001-05 | Token de caja y codigo de vinculacion; middleware propio (ADR 0008) | RF-001-08, RF-001-09, RNF-001-04 | Hecha | `tests/Feature/Api/LinkRegisterTest.php` |
| T-001-06 | `POST /api/v1/registers/link`, `GET /api/v1/bootstrap`, `GET /api/v1/ping`, limites y `docs/contracts/api-v1.md` | RF-001-09, RNF-001-05 | Hecha | `tests/Feature/Api/ContractTest.php` |
| T-001-07 | Revocar caja y desactivar persona, con auditoria sin secretos | RF-001-12, RF-001-13 | Hecha | `tests/Feature/Panel/MerchantResourceTest.php`, `tests/Security/*` |

## App

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-001-08 | Capas `data`, `features`, `ui`, Riverpod y prueba de imports de la interfaz | Plan, seccion 1 | Hecha | `test/architecture_test.dart` |
| T-001-09 | Base drift con `merchants`, `staff_members`, `registers`, `outbox`, `settings` | RF-001-09 | Hecha | `test/features/local_store_test.dart` |
| T-001-10 | Cliente de la API con los JSON del contrato | RF-001-09 | Hecha | `test/data/api_client_test.dart` |
| T-001-11 | Pantalla de vinculacion; token en almacenamiento seguro | RF-001-08, RF-001-09, RNF-001-04 | Hecha | `test/ui/flow_test.dart` |
| T-001-12 | Pantalla de PIN sin internet, con bloqueo tras 5 errores | RF-001-10, RF-001-11 | Hecha | `test/features/pin_authenticator_test.dart` |
| T-001-13 | Caja revocada: aviso y conservacion de pendientes | RF-001-12 | Hecha | `test/features/link_service_test.dart` |

## Cierre

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-001-14 | Punta a punta: crear comercio, crear caja, vincular, entrar con PIN | CA-001-01 a CA-001-04 | Hecha en dos mitades (ver spec, seccion 10) | CI verde |
| T-001-15 | Actualizar la spec y pasarla a Implementada | Principio 3 | Hecha | Revision de Ronaldo |
