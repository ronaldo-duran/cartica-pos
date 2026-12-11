# 010 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-010-01 | Dieta automatica del CI al pasar a privado | RF-010-01 | Hecha | `.github/workflows/ci.yml`, actionlint |
| T-010-02 | Workflow de despliegue por etiqueta, solo con repositorio privado | RF-010-02, CA-010-02 | Hecha | `.github/workflows/cloud-deploy.yml` |
| T-010-03 | Archivos del servidor y guia de montaje | RF-010-02 | Hecha | `deploy/`, `docs/deployment.md` |
| T-010-04 | Copia cifrada y restauracion | RF-010-03, CA-010-01 | Hecha | `deploy/backup.sh`, `deploy/restore.sh`, prueba local |
| T-010-05 | Avisos de error sin datos personales | RF-010-05 | Hecha | `cloud/tests/Feature/Monitoring/ErrorAlertsTest.php` |
| T-010-06 | Textos legales ampliados | RF-010-06 | Hecha (borrador) | `cloud/tests/Feature/ProductionTest.php` |
| T-010-07 | Guia de arranque publica | RF-010-07 | Hecha | `ProductionTest.php` |
| T-010-08 | Lista de equipos probados | RF-010-08 | Plantilla lista; se llena con el piloto | `docs/hardware.md` |
| T-010-09 | Pasar el repositorio a privado | RF-010-01, CA-010-02 | Pendiente (Ronaldo) | |
| T-010-10 | Crear el VPS, el dominio, el bucket y la vigilancia | RF-010-02 a RF-010-04 | Pendiente (Ronaldo) | `docs/deployment.md` |
| T-010-11 | Revision del abogado | RF-010-06 | Pendiente (Ronaldo y Laura) | |
| T-010-12 | Simulacro de restauracion en un servidor limpio | CA-010-01 | Pendiente (despues de T-010-10) | `docs/deployment.md` |
