# 010 · Puesta en produccion del piloto

- **Estado:** Implementada en el repositorio (faltan los pasos de Ronaldo)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001 a 009, ADR 0003

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

Lo que hace falta para que el primer comercio venda de verdad: el
repositorio privado, la nube desplegada en un VPS con copias de seguridad y
vigilancia, los textos legales y el acompanamiento del primer dia.

## 2. Objetivos

- El piloto vende una semana completa sin perder una venta.
- Si la nube se cae, nos enteramos antes que el comercio, y el comercio sigue
  vendiendo.
- Una copia de la base de la nube se puede restaurar en menos de 1 hora.

### Fuera de alcance

- Alta disponibilidad con varios servidores.
- Facturacion electronica (spec 015).

## 3. Historias de usuario

### HU-010-01 · Nube confiable

Como **socio** quiero la nube en un servidor con copias y vigilancia para no
perder datos de los comercios.

### HU-010-02 · Codigo protegido

Como **socio** quiero que el repositorio pase a privado antes de que el primer
comercio use el POS.

### HU-010-03 · Reglas claras

Como **dueno de un comercio** quiero leer los terminos y la politica de datos
del POS antes de aceptarlos.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-010-01 | El repositorio pasa a privado antes del primer despliegue a produccion, y la integracion continua pasa a la dieta del ADR 0005. | HU-010-02 | Alta |
| RF-010-02 | La nube se despliega en un VPS por etiqueta `cloud-vX.Y.Z`, con HTTPS, y solo Ronaldo crea etiquetas. | HU-010-01 | Alta |
| RF-010-03 | La base de la nube tiene copia diaria cifrada fuera del VPS, con 30 dias de historia y una prueba de restauracion documentada. | HU-010-01 | Alta |
| RF-010-04 | Un servicio externo de vigilancia revisa `/up` cada 5 minutos o menos y avisa por correo si falla (ADR 0010). | HU-010-01 | Alta |
| RF-010-05 | Los errores de la nube se registran sin datos personales y avisan al equipo. | HU-010-01 | Media |
| RF-010-06 | Terminos de uso y politica de datos del POS, con el POS como encargado de los datos de clientes del comercio, revisados por un abogado. | HU-010-03 | Alta |
| RF-010-07 | Una guia de arranque para el comercio: instalar, vincular la caja, conectar la impresora, abrir y cerrar caja. | HU-010-03 | Media |
| RF-010-08 | Una lista de equipos e impresoras probados en `docs/hardware.md`. | HU-010-03 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-010-01 | El VPS cuesta menos de 15 USD al mes con el piloto. | Factura |
| RNF-010-02 | Ningun secreto en el repositorio ni en los logs del CI. | gitleaks y revision |

## 6. Modelo conceptual

No agrega entidades de negocio.

## 7. Criterios de aceptacion

### CA-010-01 · Restaurar (RF-010-03)

- **Dado** la copia de anoche
- **Cuando** se restaura en un servidor limpio
- **Entonces** la nube arranca con los datos de anoche en menos de 1 hora.

### CA-010-02 · Privado antes del piloto (RF-010-01)

- **Dado** el despliegue `cloud-v1.0.0`
- **Cuando** se revisa la visibilidad del repositorio
- **Entonces** es privado.

## 8. Consideraciones de seguridad y privacidad

- Ley 1581: registro de bases de datos si aplica, canal de atencion de
  titulares y politica publicada.
- Llaves del servidor y de firma fuera del repositorio.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-010-01 | ¿Que proveedor de VPS y que dominio? | Ronaldo | Resuelta 2026-12-11 (recomendado, ADR 0010): VPS pequeno en el este de Estados Unidos (Hetzner Cloud en Ashburn; alternativas DigitalOcean o Vultr) y el subdominio `pos.` del dominio de Cartica. Falta crear la cuenta |
| PA-010-02 | ¿Quien da soporte el primer dia y en que horario? El acuerdo de socios pone el soporte de primer nivel en los socios. | Ronaldo y Laura | Abierta. Recomendacion: un socio presencial en la apertura y el cierre del primer dia; despues, WhatsApp en el horario del comercio la primera semana |

## 10. Cambios al implementar

- RF-010-01: la integracion continua lee si el repositorio es privado y
  aplica sola la dieta del ADR 0005 (sin matriz, sin APK ni Windows fuera de
  las etiquetas, y nada pesado si el pull request solo toca documentacion).
  La nube queda en dos trabajos (calidad y pruebas), no en uno: se acepta.
- RF-010-02 y CA-010-02: `.github/workflows/cloud-deploy.yml` despliega con
  la etiqueta `cloud-vX.Y.Z` solo si `DEPLOY_ENABLED` es `true` y se niega
  si el repositorio sigue publico. El servidor se arma con `deploy/` y
  `docs/deployment.md`.
- RF-010-03: `deploy/backup.sh` cifra con `age` la base y los archivos y los
  sube con `rclone`; `deploy/restore.sh` los trae de vuelta. Se probo de
  punta a punta en local con PostgreSQL: copia y restauracion iguales.
- RF-010-04: el plan gratuito de los servicios de vigilancia revisa cada 3 a
  5 minutos; se ajusto el requisito (ADR 0010).
- RF-010-05: correo al equipo (`POS_ALERTS_EMAIL`) con clase, archivo, linea
  y ruta de cada error, sin mensaje ni datos de la peticion, una vez cada 10
  minutos por error.
- RF-010-06: terminos y politica ampliados (POS encargado de los datos de
  clientes del comercio, plazos de la Ley 1581, canal
  `LEGAL_CONTACT_EMAIL`). Siguen como borrador hasta la revision del
  abogado; version `2026-12-11.2`.
- RF-010-07: guia publica en `/guia`.
- RF-010-08: `docs/hardware.md` con el equipo minimo y la tabla de modelos
  probados, que se llena con el piloto.

## 11. Referencias

- ADR 0003, ADR 0005, ADR 0010. Constitucion, principio 7.
- `docs/deployment.md`.
