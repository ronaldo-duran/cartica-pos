# 009 · Instalacion y actualizacion de la app

- **Estado:** Implementada
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001, ADR 0006

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

Mientras haya pocos comercios, la app se instala sin tienda: un APK en
Android y un instalador en Windows, descargados desde la nube del POS. Como
no hay tienda que actualice sola, la app misma avisa cuando hay una version
nueva y la instala.

## 2. Objetivos

- Un comercio instala la app en menos de 3 minutos con un enlace.
- Una version nueva llega a todas las cajas en menos de 24 horas.
- Ninguna caja queda trabada sin poder sincronizar por una version vieja sin
  saber por que.

### Fuera de alcance

- Play Store, Microsoft Store y App Store (ADR 0006).
- iPhone y iPad.

## 3. Historias de usuario

### HU-009-01 · Instalar

Como **dueno** quiero descargar la app desde un enlace e instalarla en mi
celular o PC.

### HU-009-02 · Actualizar

Como **cajero** quiero que la app me avise cuando hay una version nueva y se
actualice con un toque, sin perder nada.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-009-01 | La nube publica una pagina de descarga con el APK y el instalador de Windows de la ultima version, con su huella SHA-256. | HU-009-01 | Alta |
| RF-009-02 | El APK y el instalador van firmados con llaves que viven fuera del repositorio, con respaldo. | HU-009-01 | Alta |
| RF-009-03 | La nube expone la version minima compatible y la ultima disponible por plataforma. | HU-009-02 | Alta |
| RF-009-04 | La app revisa al arrancar y cada 6 horas; si hay version nueva ofrece actualizar, y si la suya ya no es compatible bloquea la venta nueva pero conserva y deja sincronizar lo pendiente cuando actualice. | HU-009-02 | Alta |
| RF-009-05 | La actualizacion nunca borra la base local; las migraciones de SQLite corren al abrir la version nueva. | HU-009-02 | Alta |
| RF-009-06 | La app no ofrece actualizar con un turno abierto si la actualizacion no es obligatoria. | HU-009-02 | Media |
| RF-009-07 | La guia de instalacion explica el permiso de origen desconocido de Android y el aviso de Play Protect. | HU-009-01 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-009-01 | Las migraciones de la base local estan probadas desde cada version publicada a la ultima. | Pruebas de migracion |
| RNF-009-02 | La app verifica la huella del archivo descargado antes de instalarlo. | Prueba |

## 6. Modelo conceptual

- **Version publicada**: plataforma, numero, archivo, huella, minima
  compatible, notas.

## 7. Criterios de aceptacion

### CA-009-01 · Actualizar sin perder (RF-009-05)

- **Dado** una caja con 20 eventos pendientes y la version 0.3.0
- **Cuando** se actualiza a la 0.4.0
- **Entonces** los 20 eventos siguen ahi y se sincronizan.

### CA-009-02 · Version incompatible (RF-009-04)

- **Dado** una caja con una version por debajo de la minima
- **Cuando** abre la app
- **Entonces** explica que debe actualizar, no deja abrir pedidos nuevos y no
  pierde nada.

## 8. Consideraciones de seguridad y privacidad

- Perder la llave de firma del APK impide actualizar las apps instaladas: va
  en un gestor de secretos con respaldo, nunca en el repositorio.
- La descarga es solo por HTTPS.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-009-01 | ¿Que fecha exige Google en Colombia la verificacion del desarrollador para instalar fuera de la tienda? Define cuando pasar a la Play Store. | Claude investiga, Ronaldo decide | Resuelta 2026-12-11 (recomendado, ADR 0009): segun el anuncio de Google, primera ola en septiembre de 2026 (Brasil, Indonesia, Singapur, Tailandia) y el resto del mundo desde 2027. Registrar la cuenta de desarrollador y el paquete antes de eso; revisar la fecha en la spec 010 |
| PA-009-02 | ¿Donde se guardan las llaves de firma (gestor de contrasenas de Ronaldo, secreto de GitHub)? | Ronaldo | Resuelta 2026-12-11 (recomendado, ADR 0009): las dos. El original en el gestor de Ronaldo con copia cifrada; la integracion continua la recibe por secretos de GitHub |

## 10. Cambios al implementar

- Publicar una version: la etiqueta `app-vX.Y.Z` arma el APK firmado y el
  instalador (`.github/workflows/app-release.yml`) y en el servidor
  `php artisan pos:release android 0.4.0 archivo.apk --min=0.3.0` la deja en
  `/descargar` y en `GET /api/v1/app-version`. No hay pantalla de
  administracion para esto en la fase 1.
- La version minima es la mayor entre `POS_MIN_APP_VERSION` y la que pide la
  ultima version publicada de la plataforma de la caja. La usan `ping`,
  `app-version` y el 426 de `events`.
- La app revisa con la sincronizacion completa (al arrancar y cada 6 horas)
  y, si la nube responde 426, revisa de una. Lo que sabe queda guardado para
  mostrarlo sin red.
- Version vieja (CA-009-02): aviso en rojo y "Nuevo pedido" deshabilitado.
  Los pedidos abiertos se pueden seguir cobrando para no dejar mesas
  colgadas; los eventos esperan en la caja hasta actualizar.
- Android abre el instalador del sistema con el APK verificado; la persona
  confirma. Windows corre el instalador de Inno Setup en modo silencioso y
  cierra la app. El instalador de Windows es por usuario, sin pedir
  administrador.
- Windows no lleva certificado de firma por ahora (ADR 0009); la pagina de
  descarga explica el aviso de SmartScreen.
- RNF-009-01: los esquemas de cada version de la base local quedan en
  `app/drift_schemas/` y una prueba migra de cada uno al ultimo con 20
  eventos pendientes, validando que el resultado sea igual a una instalacion
  nueva.
- La pantalla de inicio de la caja ahora se desplaza: con el aviso de version
  no cabia en un celular.

## 11. Referencias

- ADR 0006.
