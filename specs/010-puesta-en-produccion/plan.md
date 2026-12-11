# 010 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado en el repositorio
- **Fecha:** 2026-12-11

## 1. Repositorio e integracion continua

- `ci.yml` aplica la dieta del ADR 0005 cuando
  `github.event.repository.private` es verdadero, con un trabajo `cambios`
  que detecta los pull requests de solo documentacion.
- `cloud-deploy.yml`: etiqueta `cloud-v*`, repositorio privado,
  `DEPLOY_ENABLED`, paquete con dependencias de produccion, copia por SSH y
  `deploy/release.sh` en el servidor; termina comprobando `/up`.

## 2. Servidor (`deploy/`)

- `Caddyfile` con HTTPS automatico.
- `systemd/`: cola, programador cada minuto y copia diaria.
- `release.sh`: enlaza `.env` y `storage` compartidos, migra, optimiza,
  cambia la version de forma atomica y guarda 5 versiones.
- `backup.sh` y `restore.sh` con `age` y `rclone`.

## 3. Nube

- `App\Support\Monitoring\ErrorAlerts` y la notificacion `ErrorAlert`,
  enganchados en `bootstrap/app.php`.
- Textos legales ampliados y `legal.contact_email`.
- Pagina `/guia`.

## 4. Documentos

- ADR 0010, `docs/deployment.md`, `docs/hardware.md`.
