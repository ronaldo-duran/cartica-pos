# 009 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- Tabla `app_releases` (de toda la plataforma) y modelo `AppRelease` con la
  ultima por numero de version y la minima por plataforma.
- Comando `pos:release`: valida version, minima y extension, guarda el
  archivo en el disco privado y calcula la huella.
- `GET /api/v1/app-version`; `ping` y `EnsureSupportedApp` usan la minima de
  la plataforma de la caja.
- `/descargar`: pagina publica con la ultima version por plataforma, huella y
  guia de instalacion. `/descargar/{plataforma}/{version}` con limite de 10
  por minuto por IP.

## 2. App

- `UpdateService`: revisa, guarda lo que sabe, descarga verificando SHA-256 e
  instala con `PlatformInstaller` (canal nativo en Android, Inno Setup en
  Windows).
- `UpdateBanner` en el inicio y "Nuevo pedido" bloqueado si la version ya no
  es compatible.
- Android: permiso para instalar paquetes, `FileProvider` limitado a la cache
  y firma desde `key.properties` o variables de entorno.
- Windows: `windows/installer/cartica_pos.iss`.
- `drift_schemas/` y prueba de migracion desde cada version.

## 3. Integracion continua

- `app-release.yml` en etiquetas `app-v*`: APK firmado, instalador y release
  de GitHub con huellas. No despliega.

## 4. Pruebas

| Capa | Que |
| --- | --- |
| Nube | publicar, rechazos, pagina y descarga, limite, contrato, minima por plataforma, 426 |
| App | semver, revision cada 6 horas, obligatoria, huella buena y mala, sincronizacion, aviso con turno abierto, instalar, version vieja, migracion de los esquemas 1 a 5 al 6 |
