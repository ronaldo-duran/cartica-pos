# 009 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-009-01 | Versiones publicadas y comando para publicar | RF-009-01, RF-009-03 | Hecha | `cloud/tests/Feature/Api/AppReleaseTest.php` |
| T-009-02 | Pagina de descarga con huella y guia | RF-009-01, RF-009-07 | Hecha | `AppReleaseTest.php` |
| T-009-03 | Version minima por plataforma en ping, app-version y events | RF-009-03, CA-009-02 | Hecha | `AppReleaseTest.php` |
| T-009-04 | Revisar al arrancar y cada 6 horas | RF-009-04 | Hecha | `app/test/features/update_service_test.dart`, `sync_service_test.dart` |
| T-009-05 | Descargar, verificar la huella e instalar | RF-009-04, RNF-009-02 | Hecha | `update_service_test.dart`, `app/test/ui/update_flow_test.dart` |
| T-009-06 | Aviso, espera al cierre del turno y bloqueo de version vieja | RF-009-04, RF-009-06, CA-009-02 | Hecha | `update_flow_test.dart` |
| T-009-07 | Migraciones desde cada version publicada | RF-009-05, RNF-009-01, CA-009-01 | Hecha | `app/test/data/migrate_all_versions_test.dart` |
| T-009-08 | Firma del APK fuera del repositorio | RF-009-02, PA-009-02 | Hecha | ADR 0009, `app/android/app/build.gradle.kts` |
| T-009-09 | APK firmado e instalador en etiquetas | RF-009-01, RF-009-02 | Hecha | `.github/workflows/app-release.yml` |
| T-009-10 | Probar instalar y actualizar en un Android y un PC reales | Objetivos | Pendiente (equipos del piloto) | |
| T-009-11 | Crear la llave y cargar los secretos | RF-009-02 | Pendiente (Ronaldo) | ADR 0009 |
