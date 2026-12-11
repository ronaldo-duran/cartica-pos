# 0010. VPS, copias cifradas y vigilancia de la nube

- **Estado:** aceptada (Ronaldo acepto lo recomendado el 2026-12-11)
- **Fecha:** 2026-12-11
- **Decide:** Ronaldo Duran

## Contexto

La spec 010 pide la nube en un VPS de menos de 15 USD al mes, con HTTPS,
copia diaria cifrada fuera del servidor, vigilancia externa y avisos de
error. Deja abierto el proveedor y el dominio (PA-010-01). A diferencia de
Cartica, el POS no esta atado al hosting compartido: necesita una cola que
corra siempre (publicar en Cartica) y PostgreSQL.

## Decision

- **Servidor:** un VPS pequeno (2 vCPU, 2 a 4 GB) con Ubuntu 24.04 LTS en
  un proveedor con centro de datos en el este de Estados Unidos, el mas
  cercano a Colombia por latencia. Recomendado: Hetzner Cloud en Ashburn;
  alternativas: DigitalOcean o Vultr en Nueva York o Miami. En todos ronda
  los 5 a 12 USD al mes.
- **Dominio:** un subdominio del dominio de Cartica, `pos.<dominio>`. No
  cuesta y no presenta a nadie como creador.
- **Pila en el servidor:** Caddy (HTTPS automatico), PHP 8.3 FPM,
  PostgreSQL 18, la cola como servicio de systemd y el programador con un
  temporizador. Archivos en `deploy/`.
- **Despliegue:** la etiqueta `cloud-vX.Y.Z` (la crea Ronaldo) empaqueta la
  nube en GitHub Actions y la activa con un cambio atomico de enlace,
  guardando las ultimas 5 versiones. El workflow se niega a correr si el
  repositorio sigue publico.
- **Copias:** `pg_dump` mas la carpeta de archivos, cifrados con `age` con
  una llave publica. La llave privada no vive en el servidor: la guarda
  Ronaldo junto con la del APK. Destino: un bucket de Cloudflare R2 (o
  Backblaze B2) por `rclone`, 30 dias de historia.
- **Vigilancia:** plan gratuito de UptimeRobot o Better Stack contra `/up`,
  aviso por correo a los socios. El plan gratuito revisa cada 3 a 5 minutos;
  cada minuto cuesta unos 7 USD al mes y no se justifica con un piloto.
- **Errores:** la propia nube manda un correo al equipo
  (`POS_ALERTS_EMAIL`) con clase, archivo, linea y ruta, sin el mensaje ni
  los datos de la peticion, una vez cada 10 minutos por error. Sin servicio
  externo de errores.

## Consecuencias

- Costo mensual estimado: VPS 5 a 12 USD, copias y vigilancia gratis dentro
  de sus cupos. Cumple RNF-010-01.
- Una sola maquina: si se cae, las cajas siguen vendiendo sin internet y
  sincronizan al volver (principio 1). No hay alta disponibilidad.
- Si se pierde la llave privada de las copias, las copias no sirven: va al
  mismo lugar seguro que la llave del APK.
- RF-010-04 pasa de "cada minuto" a "cada 5 minutos o menos".

## Alternativas consideradas

- **Hosting compartido como Cartica:** sin cola permanente ni PostgreSQL.
- **Sentry u otro servicio de errores:** mas detalle, pero otro proveedor
  que recibe datos; el correo alcanza para un piloto.
- **Copias del proveedor del VPS:** quedan en la misma cuenta; si la cuenta
  se pierde, se pierden las copias.
