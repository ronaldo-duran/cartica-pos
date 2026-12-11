# 0009. Firma y publicacion de la app sin tienda

- **Estado:** aceptada (Ronaldo acepto lo recomendado el 2026-12-11)
- **Fecha:** 2026-12-11
- **Decide:** Ronaldo Duran

## Contexto

La app se instala sin tienda (ADR 0006). Android solo acepta una
actualizacion si viene firmada con la misma llave que la version instalada:
si la llave se pierde, cada caja tiene que desinstalar y volver a vincular.
El repositorio es publico (ADR 0003), asi que la llave nunca puede entrar
ahi. La spec 009 deja abiertas donde se guarda la llave (PA-009-02) y cuando
exige Google la verificacion del desarrollador (PA-009-01).

## Decision

- **Llave de Android:** un solo almacen `.jks` creado por Ronaldo con
  `keytool`, guardado en su gestor de contrasenas con una copia cifrada fuera
  del computador. La integracion continua la recibe como secretos de GitHub
  (`CARTICA_POS_KEYSTORE_BASE64`, `CARTICA_POS_KEYSTORE_PASSWORD`,
  `CARTICA_POS_KEY_ALIAS`, `CARTICA_POS_KEY_PASSWORD`). En local va en
  `app/android/key.properties`, que esta en `.gitignore`.
- **Windows sin certificado de firma por ahora:** cuesta cada ano y el piloto
  es uno solo. La pagina de descarga explica el aviso de SmartScreen. Se
  revisa cuando haya varios comercios en Windows.
- **Publicacion en dos pasos:** la etiqueta `app-vX.Y.Z` (la crea Ronaldo)
  arma el APK firmado y el instalador en un release de GitHub con sus
  huellas. En el servidor, `php artisan pos:release` los publica en la
  pagina de descarga y en `GET /api/v1/app-version`. Ningun flujo despliega
  solo.
- **Verificacion de Google:** el anuncio de Google pone la primera ola en
  septiembre de 2026 (Brasil, Indonesia, Singapur y Tailandia) y el resto del
  mundo desde 2027. Antes de que llegue a Colombia, Ronaldo registra la
  cuenta de desarrollador (la misma de la Play Store) y el nombre del paquete
  `online.cartica.cartica_pos` con la llave de este ADR. La fecha exacta se
  vuelve a revisar en la spec 010.

## Consecuencias

- Perder la llave obliga a reinstalar todas las cajas: el respaldo es parte
  del trabajo de Ronaldo, no del repositorio.
- Sin la llave en los secretos, el flujo de release falla en vez de publicar
  un APK firmado con la llave de depuracion.
- Windows mostrara el aviso de SmartScreen hasta comprar un certificado.

## Alternativas consideradas

- **Play App Signing desde ya:** exige la cuenta de la Play Store y no sirve
  para instalar fuera de la tienda; queda para cuando se pase a la tienda.
- **Llave en el servidor de la nube:** mezcla la nube con la firma y la deja
  expuesta si alguien entra al servidor.
