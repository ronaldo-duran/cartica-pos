# 0006. La app se instala sin tienda mientras haya pocos comercios

- **Estado:** propuesta
- **Fecha:** 2026-12-09
- **Decide:** Ronaldo Duran

## Contexto

Publicar en la Play Store cuesta 25 USD una sola vez; en la App Store, unos 99
USD al ano. Para el comercio piloto lo importante es instalar rapido.

## Decision

- **Android:** APK firmado, descargado desde un enlace de la nube del POS.
- **Windows:** instalador firmado (`.msix` o `.exe`).
- **iPhone y iPad:** fuera hasta que un comercio lo pida.
- **Actualizaciones:** la app consulta a la nube la version minima y la ultima
  disponible. Ofrece actualizar, y obliga solo si su version ya no es
  compatible con la sincronizacion.
- Se publica en la Play Store cuando haya varios comercios, o antes si Google
  exige verificar al desarrollador para instalar fuera de la tienda en
  Colombia (por confirmar la fecha).

## Consecuencias

- La llave de firma del APK es un secreto critico: si se pierde, no se puede
  actualizar la app instalada. Vive fuera del repositorio, con respaldo.
- El mecanismo de actualizacion es parte de la fase 1 (spec 009), no un extra.
- El dispositivo pide una vez el permiso de instalar apps de origen
  desconocido, y Play Protect puede mostrar un aviso.
