# Puesta en produccion de la nube

Guia para montar la nube en el VPS y operarla (spec 010, ADR 0010). Nada de
esto lo corre un agente: lo hace Ronaldo.

## 1. Antes de desplegar

1. **Pasar el repositorio a privado** (RF-010-01, CA-010-02). Settings,
   General, Danger Zone, Change visibility. La integracion continua aplica
   sola la dieta del ADR 0005 y el workflow de despliegue se niega a correr
   mientras sea publico.
2. Revisar que no haya secretos en la historia: el CI corre gitleaks en cada
   pull request.
3. Llevar los textos legales a un abogado (RF-010-06) y subir
   `config/legal.php` cuando cambien.

## 2. Crear el servidor

1. VPS con Ubuntu 24.04, 2 vCPU y 2 a 4 GB, en el este de Estados Unidos
   (ADR 0010). Entrar solo con llave SSH; desactivar la contrasena.
2. Apuntar `pos.<dominio>` al VPS (registro A).
3. Instalar lo necesario:

   ```bash
   sudo apt update && sudo apt install -y caddy postgresql-18 php8.3-fpm \
     php8.3-pgsql php8.3-gd php8.3-mbstring php8.3-xml php8.3-curl \
     php8.3-intl php8.3-zip php8.3-bcmath age rclone unzip ufw
   sudo ufw allow OpenSSH && sudo ufw allow 80 && sudo ufw allow 443 && sudo ufw enable
   ```

   PostgreSQL 18 sale del repositorio oficial de PostgreSQL y PHP 8.3 del de
   Ondrej si la imagen no los trae.

4. Usuario y carpetas:

   ```bash
   sudo adduser --disabled-password cartica && sudo usermod -aG www-data cartica
   sudo mkdir -p /srv/cartica-pos/{releases,shared} && sudo chown -R cartica:www-data /srv/cartica-pos
   ```

   Darle a `cartica` permiso para recargar PHP sin contrasena (lo usa
   `deploy/release.sh`):
   `cartica ALL=NOPASSWD: /usr/bin/systemctl reload php8.3-fpm` en
   `/etc/sudoers.d/cartica`.

5. Base de datos: `sudo -u postgres createuser -P cartica_pos` y
   `sudo -u postgres createdb -O cartica_pos cartica_pos`.
6. `/srv/cartica-pos/shared/.env` a partir de `cloud/.env.example` con
   `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=https://pos.<dominio>`,
   `APP_KEY` nuevo (`php artisan key:generate --show`), la base, el correo
   (`MAIL_*`), `POS_ALERTS_EMAIL`, `CARTICA_API_URL` y `LOG_LEVEL=warning`.
   Permisos `640`.
7. Caddy: copiar `deploy/Caddyfile` a `/etc/caddy/Caddyfile` con el dominio
   real y `sudo systemctl reload caddy`. Caddy saca el certificado solo.
8. Servicios: copiar `deploy/systemd/*` a `/etc/systemd/system/` y
   `sudo systemctl enable --now cartica-pos-queue cartica-pos-scheduler.timer cartica-pos-backup.timer`.

## 3. Desplegar

1. En GitHub, variables del repositorio: `DEPLOY_ENABLED=true`,
   `DEPLOY_HOST=pos.<dominio>`, `DEPLOY_USER=cartica`. Secretos:
   `CARTICA_POS_DEPLOY_SSH_KEY` (una llave nueva solo para desplegar, con su
   publica en `~cartica/.ssh/authorized_keys`) y
   `CARTICA_POS_DEPLOY_KNOWN_HOSTS` (`ssh-keyscan pos.<dominio>`). Crear el
   entorno `production` en Settings, Environments, y si se quiere, exigir
   aprobacion.
2. Etiquetar: `git tag cloud-v1.0.0 && git push origin cloud-v1.0.0`. El
   workflow `cloud-deploy.yml` empaqueta, copia, migra, cambia la version y
   comprueba `/up`.
3. La primera vez: crear el usuario administrador desde el registro del panel
   y publicar la app (`php artisan pos:release`, spec 009).

**Volver atras:** `bash /srv/cartica-pos/releases/<etiqueta-anterior>/deploy/release.sh /srv/cartica-pos/releases/<etiqueta-anterior>`.
Ojo: no deshace migraciones.

## 4. Copias (RF-010-03)

1. En un computador propio: `age-keygen -o cartica-pos-copias.key`. La
   llave **privada** va al gestor de contrasenas, junto a la del APK. Nunca
   al servidor.
2. Bucket en Cloudflare R2 (o Backblaze B2) y `rclone config` en el servidor
   con un remoto, por ejemplo `r2`.
3. `/srv/cartica-pos/shared/backup.env`:

   ```bash
   BACKUP_RECIPIENT=age1...        # la llave publica
   BACKUP_REMOTE=r2:cartica-pos-copias
   DB_DATABASE=cartica_pos
   DB_USERNAME=cartica_pos
   PGPASSWORD=...
   STORAGE_DIR=/srv/cartica-pos/shared/storage/app
   KEEP_DAYS=30
   ```

4. Corre cada dia a las 3:30 de Colombia. Probar a mano:
   `sudo systemctl start cartica-pos-backup` y revisar el bucket.

### Simulacro de restauracion (CA-010-01)

Una vez antes del piloto y luego cada 3 meses:

1. Servidor limpio con los pasos 2.3 a 2.5.
2. Copiar la llave privada a un archivo temporal.
3. `BACKUP_REMOTE=r2:cartica-pos-copias DB_DATABASE=cartica_pos DB_USERNAME=cartica_pos PGPASSWORD=... STORAGE_DIR=/srv/cartica-pos/shared/storage/app deploy/restore.sh llave.key`
4. Desplegar la misma etiqueta, entrar al panel y comparar las ventas de
   ayer. Anotar cuanto tomo: debe ser menos de 1 hora.
5. Borrar la llave temporal.

`deploy/backup.sh` y `deploy/restore.sh` aceptan una carpeta local como
`BACKUP_REMOTE` para probarlos sin bucket.

## 5. Vigilancia (RF-010-04, RF-010-05)

- Cuenta gratuita en UptimeRobot o Better Stack: monitor HTTP a
  `https://pos.<dominio>/up`, cada 5 minutos o menos, aviso por correo a
  los socios.
- Errores de la nube: llegan a `POS_ALERTS_EMAIL`, sin datos personales.
  El detalle esta en `/srv/cartica-pos/shared/storage/logs/laravel.log`.
- Si la nube se cae, las cajas siguen vendiendo y sincronizan al volver.

## 6. Primer dia del piloto

Ver la guia publica en `/guia` (RF-010-07) y `docs/hardware.md`. Soporte:
PA-010-02.
