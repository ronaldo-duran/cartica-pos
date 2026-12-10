# 001 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

Cada tarea cabe en un pull request pequeno, referencia sus requisitos y dice
como se verifica. El orden importa: cada una se apoya en las anteriores.

## Nube

| ID | Tarea | Requisitos | Verificacion |
| --- | --- | --- | --- |
| T-001-01 | Modelos y migraciones de `merchants`, `users`, `staff_members`, `registers`, `register_link_codes` con ULID y enums | RF-001-04, RF-001-05, RF-001-07 | Pest en los dos motores |
| T-001-02 | Trait `BelongsToMerchant` y `MerchantScope`, con prueba de arquitectura que obliga a usarlo | RNF-001-01 | Pest arch |
| T-001-03 | Instalar Filament 5 con tema propio, registro del dueno, verificacion de correo, recuperacion y aceptacion legal | RF-001-01, RF-001-02, RF-001-03 | Pest feature + Playwright esencial |
| T-001-04 | Recursos del panel: comercio, usuarios de caja (PIN con confirmacion, nunca visible) y cajas | RF-001-04 a RF-001-07, RF-001-12 | Pest feature + IDOR |
| T-001-05 | Guard de token de caja y codigo de vinculacion (generar, vencer, usar una vez); decidir Sanctum o guard propio | RF-001-08, RF-001-09, RNF-001-04 | Pest feature + seguridad |
| T-001-06 | `POST /api/v1/registers/link`, `GET /api/v1/bootstrap`, `GET /api/v1/ping` con limites de peticiones y `docs/contracts/api-v1.md` | RF-001-09, RNF-001-05 | Pest + JSON de ejemplo |
| T-001-07 | Revocar caja y desactivar usuario, con auditoria | RF-001-12, RF-001-13 | Pest feature |

## App

| ID | Tarea | Requisitos | Verificacion |
| --- | --- | --- | --- |
| T-001-08 | Estructura por capas, Riverpod y prueba de arquitectura de imports | Plan, seccion 1 | flutter_test |
| T-001-09 | Base drift con tablas `merchant`, `staff_members`, `register`, `outbox` y migraciones probadas | RF-001-09 | flutter_test |
| T-001-10 | Cliente de la API con los JSON de ejemplo del contrato | RF-001-09 | flutter_test (contrato) |
| T-001-11 | Pantalla de vinculacion con codigo; guarda el token en almacenamiento seguro | RF-001-08, RF-001-09, RNF-001-04 | widget + integracion |
| T-001-12 | Pantalla de PIN sin internet, con bloqueo tras 5 errores | RF-001-10, RF-001-11 | unit + widget |
| T-001-13 | Manejo de caja revocada: aviso y conservacion de pendientes | RF-001-12 | integracion |

## Cierre

| ID | Tarea | Requisitos | Verificacion |
| --- | --- | --- | --- |
| T-001-14 | Prueba de punta a punta: crear comercio, crear caja, vincular la app, entrar con PIN | CA-001-01 a CA-001-04 | CI verde en todos los jobs |
| T-001-15 | Actualizar la spec si algo cambio y pasarla a Implementada | Principio 3 | Revision de Ronaldo |
