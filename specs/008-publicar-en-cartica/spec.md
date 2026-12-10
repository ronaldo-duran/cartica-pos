# 008 · Publicar la carta en Cartica

- **Estado:** Borrador
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 002, ADR 0004; del lado de Cartica, una spec nueva en
  `cartica-online` con la API de integracion

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

Cartica es el plus del POS. Un comercio que usa los dos edita la carta una
sola vez, en el POS, y la nube del POS la publica en Cartica: productos,
precios, adicionales y agotados. La app de la caja nunca habla con Cartica.

## 2. Objetivos

- Un agotado marcado en la caja se ve en Cartica en menos de 1 minuto cuando
  hay internet.
- Un cambio de carta en el panel del POS se ve en Cartica en menos de 1
  minuto.
- Si Cartica no responde, el POS sigue igual y reintenta solo.

### Fuera de alcance

- Pedidos de la carta de Cartica entrando a la caja (spec 013).
- Editar en Cartica lo que maneja el POS.
- Perfil, horario, colores, redes, QR, televisor y vitrina: siguen en Cartica.

## 3. Historias de usuario

### HU-008-01 · Conectar Cartica

Como **dueno** quiero conectar mi comercio de Cartica pegando un token, para
que mi carta se publique sola.

### HU-008-02 · Una sola carta

Como **dueno** quiero que lo que cambio en el POS aparezca en Cartica sin
editarlo dos veces.

### HU-008-03 · Desconectar

Como **dueno** quiero desconectar Cartica cuando quiera, y que mi carta en
Cartica vuelva a ser editable alla.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-008-01 | El dueno pega en el panel del POS el token que genera en el panel de Cartica; el POS lo verifica contra Cartica y muestra el comercio conectado. | HU-008-01 | Alta |
| RF-008-02 | Al conectar, si el POS no tiene carta, ofrece importarla de Cartica (spec 002); si ya tiene, ofrece reemplazar la de Cartica. | HU-008-01 | Alta |
| RF-008-03 | Cada cambio de carta en el POS se publica completo en Cartica con su numero de version; Cartica ignora versiones viejas o repetidas. | HU-008-02 | Alta |
| RF-008-04 | Cada cambio de agotado o disponible se publica al instante por producto. | HU-008-02 | Alta |
| RF-008-05 | Cada elemento viaja con su identificador del POS (`external_id`) para que Cartica sepa que actualizar y que borrar. | HU-008-02 | Alta |
| RF-008-06 | Si Cartica falla, el POS reintenta con espera creciente y muestra en el panel la ultima publicacion exitosa y el error. | HU-008-02 | Alta |
| RF-008-07 | El dueno puede desconectar; el POS deja de publicar y le pide a Cartica liberar la carta para editarla alla. | HU-008-03 | Media |
| RF-008-08 | Si el plan de Cartica tiene tope de productos (plan Gratis), el POS avisa cuales quedan por fuera antes de publicar. | HU-008-02 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-008-01 | El token de Cartica se guarda cifrado y nunca aparece en logs. | Prueba |
| RNF-008-02 | La publicacion corre en cola, nunca dentro de la peticion del panel. | Prueba de arquitectura |
| RNF-008-03 | El contrato con Cartica esta versionado en `docs/contracts/cartica-v1.md` y coincide con la spec de `cartica-online`. | Revision |

## 6. Modelo conceptual

- **Conexion con Cartica**: comercio del POS, comercio de Cartica, token,
  ultima version publicada, estado.

## 7. Criterios de aceptacion

### CA-008-01 · Agotado hasta Cartica (RF-008-04)

- **Dado** un comercio conectado con Cartica y una caja en linea
- **Cuando** el cajero marca "Pizza hawaiana" como agotada
- **Entonces** en menos de 1 minuto la carta publica de Cartica la muestra
  agotada.

### CA-008-02 · Cartica caida (RF-008-06)

- **Dado** que Cartica no responde
- **Cuando** el dueno cambia un precio
- **Entonces** el POS guarda el cambio, reintenta y publica cuando Cartica
  vuelve, sin intervencion.

## 8. Consideraciones de seguridad y privacidad

- Solo viaja la carta; ningun dato de ventas ni de clientes sale hacia
  Cartica en esta spec.
- La API de Cartica exige el token del comercio y limita las peticiones.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-008-01 | ¿Las fotos de producto viajan del POS a Cartica? Ligada a PA-002-01. | Ronaldo | Abierta |
| PA-008-02 | ¿El POS incluye Cartica en su precio o el comercio paga los dos? Ligada a PA-001-03. | Ronaldo y Laura | Abierta |

## 10. Referencias

- ADR 0004. Constitucion, principio 8.
- Spec pendiente en `cartica-online`: API de integracion con el POS.
