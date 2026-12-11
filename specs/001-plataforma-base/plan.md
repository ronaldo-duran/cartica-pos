# 001 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-10

> El plan responde **como**. Si el como cambia el alcance, el costo o la
> seguridad, primero va un ADR en `docs/adr/`.

## 1. Arquitectura

```text
Panel web (Filament 5, /panel) ──┐
                                 ├── Nube Laravel ── PostgreSQL 18
App de caja (Flutter) ── HTTPS ──┘   /api/v1/*
   └── SQLite local + almacenamiento seguro (token)
```

- **Nube:** convencion de Laravel: modelos en `app/Models`, enums en
  `app/Enums`, una accion por caso de uso en `app/Actions/<Contexto>`
  (`LinkRegister`, `CreateStaffMember`), HTTP de la caja en
  `app/Http/Api/V1` (controladores finos y finales, Form Requests) y panel en
  `app/Filament`. Se descarto `app/Domain` para no pelear con los generadores
  de Laravel y Filament.
- **Aislamiento:** trait `BelongsToMerchant` con global scope
  `MerchantScope` que lee el comercio de `App\Support\Tenancy\Tenant`: lo
  fija la caja autenticada o lo deduce del dueno con sesion. Sin ninguno
  (consola, semillas) no filtra. Prueba: todo modelo con `merchant_id` usa el
  trait (`tests/Feature/TenancyTest.php`).
- **Autenticacion:** el dueno con sesion web de Laravel (guard `web`). La caja
  con token propio y middleware `AuthenticateRegister` (ADR 0008): token
  `crt_` mas 40 caracteres, en la base solo su SHA-256.
- **App:** capas `lib/src/<feature>/{data,domain,ui}`. La interfaz nunca
  llama a la red: habla con repositorios que leen SQLite; un servicio de
  sincronizacion habla con la nube (prueba de arquitectura con
  `import_lint` o un test que revisa los `import`).

## 2. Modelo de datos

### Nube

| Tabla | Columna | Tipo | Notas |
| --- | --- | --- | --- |
| merchants | id | ulid | |
| | name | string(120) | |
| | tax_id | string(20), null | NIT o cedula |
| | address, phone | string, null | |
| | timezone | string(64) | `America/Bogota` |
| | logo_path | string, null | recodificado al subir |
| users | id, merchant_id | ulid | dueno del panel |
| | name, email, password | | correo unico, verificado |
| | email_verified_at | timestamp, null | |
| staff_members | id, merchant_id | ulid | usuario de caja |
| | name | string(80) | |
| | role | string | enum `StaffRole`: owner, cashier, kitchen |
| | pin_hash | string | bcrypt; unicidad por comercio se valida en la accion |
| | is_active | boolean | |
| registers | id, merchant_id | ulid | caja |
| | name | string(40) | |
| | prefix | string(3) | unico por comercio |
| | token_hash | string(64), null | SHA-256 |
| | linked_at, revoked_at, last_seen_at | timestamp, null | |
| register_link_codes | id, register_id | ulid | |
| | code_hash | string(64) | 8 caracteres sin ambiguos |
| | expires_at, used_at | timestamp | |
| legal_acceptances | id, user_id | ulid | texto, version, ip, fecha |
| audits | | | owen-it/laravel-auditing, sin PIN ni tokens |

Reglas: Schema Builder, sin `ENUM` nativo, fechas UTC, ULID como clave.

### App (SQLite, con drift)

| Tabla | Columna | Notas |
| --- | --- | --- |
| merchant | id, name, timezone | una fila |
| staff_members | id, name, role, pin_hash, is_active | copia de la nube |
| register | id, name, prefix | esta caja |
| outbox | ulid, type, schema_version, payload, created_at, sent_at | base de la spec 004 |

El token de la caja va en `flutter_secure_storage`, no en SQLite.

## 3. Contratos

| Contrato | Entrada | Salida | Autorizacion |
| --- | --- | --- | --- |
| `POST /api/v1/registers/link` | `code`, `device_name`, `app_version`, `platform` | `token`, comercio, caja, usuarios con `pin_hash` | publico, limite 5/min por IP |
| `GET /api/v1/bootstrap` | | comercio, caja, usuarios activos | token de caja |
| `GET /api/v1/ping` | | hora del servidor, version minima de app | token de caja |
| Panel `/panel/registro` | formulario de cuenta | correo de verificacion | publico, limite |
| Panel `/panel` recursos | Comercio, Usuarios de caja, Cajas | | dueno verificado |

Los contratos de la API se documentan en `docs/contracts/api-v1.md` y tienen
pruebas de contrato en la nube y en la app con los mismos ejemplos JSON.

## 4. Seguridad

- Policies por modelo; global scope por comercio; pruebas de IDOR para cada
  endpoint y recurso del panel.
- `pin_hash` con bcrypt costo 10 (la caja lo verifica sin red). Se acepta
  que un PIN de 4 a 6 digitos es debil contra fuerza bruta local; lo
  compensan el bloqueo de 5 intentos y que la base vive en el dispositivo del
  comercio.
- Cabeceras de seguridad, CSP del panel, `APP_DEBUG=false` en produccion.
- Limites de peticiones en `config/security.php`.

## 5. Pruebas

| Capa | Que | Herramienta |
| --- | --- | --- |
| Nube unit | acciones (`LinkRegister`, `CreateStaffMember`) | Pest |
| Nube feature | API y panel, en PostgreSQL y SQLite | Pest |
| Nube seguridad | IDOR, limites, token revocado | Pest, `tests/Security` |
| Nube arquitectura | scope por comercio, controladores finales | Pest arch |
| App unit | verificacion de PIN, bloqueo, repositorios | flutter_test |
| App widget | pantalla de vinculacion y de PIN | flutter_test |
| App integracion | vincular contra una nube falsa | flutter_test + `http` mock |
| Contrato | mismos JSON de ejemplo en los dos lados | Pest + flutter_test |

## 6. Dependencias nuevas

| Lado | Paquete | Para que |
| --- | --- | --- |
| Nube | `filament/filament` 5 | panel del dueno |
| Nube | `owen-it/laravel-auditing` | auditoria |
| App | `drift` (y `drift_dev`, `build_runner` en desarrollo) | SQLite tipado y migraciones. `sqlite3` 3 trae SQLite por sus hooks, asi que `sqlite3_flutter_libs` ya no hace falta |
| App | `bcrypt` | verificar el PIN sin red contra el hash de PHP (`$2y$`) |
| App | `path_provider`, `path` | ubicar la base de la caja |
| App | `flutter_secure_storage` | token de la caja |
| App | `http` | cliente de la API |
| App | `flutter_riverpod` | estado e inyeccion de dependencias |

## 7. Riesgos

| Riesgo | Mitigacion |
| --- | --- |
| drift en Windows necesita la DLL de SQLite | `sqlite3` 3 la trae por hooks; probado en el job de Windows |
| Filament 5 en el contenedor de desarrollo | misma receta de composer que Cartica |
| Reloj del dispositivo desfasado | `GET /ping` devuelve la hora del servidor y la app guarda el desfase |
