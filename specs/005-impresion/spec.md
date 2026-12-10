# 005 · Impresion de comanda y ticket

- **Estado:** Borrador
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 003, ADR 0001

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

La caja imprime la comanda para la cocina y el ticket para el cliente en
impresoras termicas, por Bluetooth, red o USB, sin necesitar internet. Si no
hay impresora, el pedido sigue igual y el ticket se puede compartir como
imagen.

## 2. Objetivos

- La comanda sale en menos de 3 segundos despues de confirmar el pedido.
- Funciona con al menos tres modelos populares de impresora termica de 58 y 80
  mm que se consiguen en Colombia (lista en `docs/hardware.md`).

### Fuera de alcance

- Pantallas de cocina (spec 011).
- Factura electronica impresa con CUFE y QR de la DIAN (spec 015).
- Impresoras de matriz o laser.

## 3. Historias de usuario

### HU-005-01 · Configurar la impresora

Como **dueno** quiero conectar la impresora de la caja una vez y que quede
guardada.

### HU-005-02 · Comanda para la cocina

Como **cajero** quiero que al confirmar un pedido salga la comanda con lo que
hay que preparar.

### HU-005-03 · Ticket para el cliente

Como **cajero** quiero imprimir el ticket con el detalle y el total, o
mandarlo por WhatsApp si no hay papel.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-005-01 | La caja busca y guarda impresoras ESC/POS por Bluetooth, red (IP y puerto) o USB, con ancho de 58 u 80 mm. | HU-005-01 | Alta |
| RF-005-02 | Cada caja asigna una impresora por estacion (cocina, bar) y una para tickets; pueden ser la misma. | HU-005-01 | Alta |
| RF-005-03 | Hay un boton de pagina de prueba. | HU-005-01 | Media |
| RF-005-04 | Al confirmar un pedido o una tanda nueva de una mesa, sale una comanda por estacion con numero, tipo, mesa, hora, items, adicionales y notas, en letra grande. | HU-005-02 | Alta |
| RF-005-05 | Al cobrar se imprime el ticket con datos del comercio, numero, items, adicionales, descuentos, total, medios de pago y vueltas, si la caja lo tiene activado. | HU-005-03 | Alta |
| RF-005-06 | El ticket dice que no es factura electronica mientras la spec 015 no exista. | HU-005-03 | Alta |
| RF-005-07 | Se puede reimprimir la comanda o el ticket de cualquier pedido del turno; la reimpresion queda marcada como copia. | HU-005-03 | Media |
| RF-005-08 | Si la impresora falla, la caja avisa, el pedido queda guardado igual y ofrece reintentar. | HU-005-02 | Alta |
| RF-005-09 | El ticket se puede compartir como imagen (WhatsApp u otra app del sistema). | HU-005-03 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-005-01 | La impresion nunca bloquea la caja: corre aparte y el cajero sigue trabajando. | Prueba |
| RNF-005-02 | El texto de la comanda y del ticket se genera con funciones puras probadas sin impresora. | Pruebas unitarias |

## 6. Modelo conceptual

- **Impresora**: conexion, ancho, estacion o tickets.
- **Comanda**: lo que va a una estacion.
- **Ticket**: el comprobante para el cliente.

## 7. Criterios de aceptacion

### CA-005-01 · Comanda por estacion (RF-005-04)

- **Dado** un pedido con una hamburguesa (cocina) y una cerveza (bar)
- **Cuando** el cajero lo confirma
- **Entonces** sale una comanda en la impresora de cocina con la hamburguesa y
  otra en la de bar con la cerveza.

### CA-005-02 · Impresora apagada (RF-005-08)

- **Dado** la impresora apagada
- **Cuando** el cajero confirma un pedido
- **Entonces** el pedido queda guardado, la caja avisa y deja reintentar.

## 8. Consideraciones de seguridad y privacidad

- El ticket de un domicilio lleva nombre, telefono y direccion solo en la
  copia del domiciliario, si el comercio lo activa.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-005-01 | ¿Que impresora tiene el piloto (modelo y conexion)? | Ronaldo | Abierta |
| PA-005-02 | ¿Se necesita abrir el cajon monedero desde la impresora? | Ronaldo, con el piloto | Abierta |

## 10. Referencias

- ADR 0001 (Flutter por la impresion), spec 003.
