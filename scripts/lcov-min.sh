#!/usr/bin/env sh
# Falla si la cobertura de lineas de un lcov.info baja del minimo.
# El codigo generado (*.g.dart) no cuenta: no lo escribe nadie.
# Uso: scripts/lcov-min.sh app/coverage/lcov.info 80
set -eu
file="$1"
min="$2"
awk -F: -v min="$min" '
  /^SF:/ { skip = ($2 ~ /\.g\.dart$/) }
  /^LF:/ { if (!skip) found += $2 }
  /^LH:/ { if (!skip) hit += $2 }
  END {
    if (found == 0) { print "Sin lineas medidas"; exit 1 }
    pct = hit * 100 / found
    printf "Cobertura de lineas: %.2f %% (%d de %d), minimo %d %%\n", pct, hit, found, min
    if (pct < min) exit 1
  }
' "$file"
