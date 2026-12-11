#!/usr/bin/env bash
# Copia diaria cifrada de la nube, fuera del servidor (spec 010, RF-010-03).
#
# Variables (en /srv/cartica-pos/shared/backup.env, fuera del repositorio):
#   BACKUP_RECIPIENT  llave publica de age; la privada NO vive en el servidor
#   BACKUP_REMOTE     destino de rclone (r2:cartica-pos-copias) o una carpeta
#   DB_DATABASE, DB_USERNAME, DB_HOST, PGPASSWORD
#   STORAGE_DIR       carpeta storage/app compartida (fotos y archivos de la app)
#   KEEP_DAYS         dias de historia (30)
set -euo pipefail

: "${BACKUP_RECIPIENT:?falta BACKUP_RECIPIENT}" "${BACKUP_REMOTE:?falta BACKUP_REMOTE}" "${DB_DATABASE:?falta DB_DATABASE}"
keep="${KEEP_DAYS:-30}"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

pg_dump --format=custom --no-owner --host="${DB_HOST:-127.0.0.1}" --username="${DB_USERNAME:-cartica_pos}" "$DB_DATABASE" \
  | age --recipient "$BACKUP_RECIPIENT" > "$work/db-$stamp.dump.age"

if [ -n "${STORAGE_DIR:-}" ] && [ -d "$STORAGE_DIR" ]; then
  tar -C "$STORAGE_DIR" -czf - . | age --recipient "$BACKUP_RECIPIENT" > "$work/storage-$stamp.tar.gz.age"
fi

if [[ "$BACKUP_REMOTE" == /* ]]; then
  mkdir -p "$BACKUP_REMOTE"
  cp "$work"/*.age "$BACKUP_REMOTE"/
  find "$BACKUP_REMOTE" -name '*.age' -mtime "+$keep" -delete
else
  rclone copy "$work" "$BACKUP_REMOTE"
  rclone delete --min-age "${keep}d" "$BACKUP_REMOTE"
fi

echo "Copia $stamp lista"
