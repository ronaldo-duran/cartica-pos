#!/usr/bin/env bash
# Restaura la ultima copia, o la que se indique (spec 010, CA-010-01).
# Uso: restore.sh /ruta/a/llave-privada-age [marca YYYYMMDDTHHMMSSZ]
# Borra y reemplaza los datos de DB_DATABASE y de STORAGE_DIR.
set -euo pipefail

key="$1"
stamp="${2:-}"
: "${BACKUP_REMOTE:?falta BACKUP_REMOTE}" "${DB_DATABASE:?falta DB_DATABASE}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if [[ "$BACKUP_REMOTE" == /* ]]; then
  cp "$BACKUP_REMOTE"/*.age "$work"/
else
  rclone copy "$BACKUP_REMOTE" "$work" --include "*${stamp}*.age"
fi

if [ -z "$stamp" ]; then
  stamp="$(find "$work" -name 'db-*.dump.age' -printf '%f\n' | sort | tail -1 | sed -E 's/^db-(.*)\.dump\.age$/\1/')"
fi
test -f "$work/db-$stamp.dump.age" || { echo "No hay copia $stamp" >&2; exit 1; }

age --decrypt --identity "$key" "$work/db-$stamp.dump.age" \
  | pg_restore --clean --if-exists --no-owner --host="${DB_HOST:-127.0.0.1}" --username="${DB_USERNAME:-cartica_pos}" --dbname="$DB_DATABASE"

if [ -n "${STORAGE_DIR:-}" ] && [ -f "$work/storage-$stamp.tar.gz.age" ]; then
  mkdir -p "$STORAGE_DIR"
  age --decrypt --identity "$key" "$work/storage-$stamp.tar.gz.age" | tar -C "$STORAGE_DIR" -xzf -
fi

echo "Restaurada la copia $stamp"
