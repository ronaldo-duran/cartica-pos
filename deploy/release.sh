#!/usr/bin/env bash
# Activa una version ya copiada al servidor (spec 010, RF-010-02).
# Uso: release.sh /srv/cartica-pos/releases/<etiqueta>
# Lo llama el workflow cloud-deploy.yml; no se corre a mano salvo para volver
# a una version anterior.
set -euo pipefail

release="$1"
base="${CARTICA_POS_BASE:-/srv/cartica-pos}"
shared="$base/shared"

test -d "$release/cloud" || { echo "No existe $release/cloud" >&2; exit 1; }
test -f "$shared/.env" || { echo "Falta $shared/.env" >&2; exit 1; }

# Lo que sobrevive entre versiones: configuracion, fotos y archivos de la app.
mkdir -p "$shared/storage/app/public" "$shared/storage/app/private" "$shared/storage/logs" \
  "$shared/storage/framework/cache" "$shared/storage/framework/sessions" "$shared/storage/framework/views"
rm -rf "$release/cloud/storage"
ln -sfn "$shared/storage" "$release/cloud/storage"
ln -sfn "$shared/.env" "$release/cloud/.env"

cd "$release/cloud"
php artisan migrate --force
php artisan storage:link --force
php artisan optimize

# Cambio atomico: la version nueva entra de una sola vez.
ln -sfn "$release" "$base/current.tmp"
mv -T "$base/current.tmp" "$base/current"

php artisan queue:restart
sudo /usr/bin/systemctl reload php8.3-fpm

# Se guardan las ultimas 5 versiones para volver atras.
ls -1dt "$base"/releases/*/ | tail -n +6 | xargs -r rm -rf

echo "Activa: $(basename "$release")"
