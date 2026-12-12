# 014 · Cobro con QR Bre-B confirmado por SMS

- **Estado:** Implementada (Ronaldo la pidio el 2026-12-11)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-11
- **Depende de:** 003, 006, 011

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El comercio recibe pagos por Bre-B (la llave del comercio o su QR). Cuando
entra un pago, el banco le manda un SMS al celular del comercio. La app lee
ese SMS y confirma sola el cobro que esta esperando ese valor, sin que el
cajero tenga que revisar el celular ni digitar nada dos veces.

## 2. Objetivos

- Un cobro por Bre-B queda confirmado en menos de 10 segundos despues de que
  llega el SMS del banco.
- El cierre de caja separa lo cobrado por Bre-B confirmado por SMS de lo
  confirmado a mano.

### Fuera de alcance

- Datafonos conectados y pasarelas (Wompi, Nequi negocios): quedan para
  despues.
- QR dinamico con el valor: Bre-B lo permite segun el banco; por ahora se
  muestra la llave o el QR fijo del comercio.
- Leer SMS en Windows o iOS.

## 3. Historias de usuario

### HU-014-01 · Cobrar por Bre-B

Como **cajero** quiero mostrar el QR o la llave y que el pago se confirme
solo cuando llegue.

### HU-014-02 · Celular del comercio

Como **dueno** quiero que el SMS lo lea el celular que tiene la SIM del
comercio aunque la caja sea un PC.

### HU-014-03 · Cuadre

Como **dueno** quiero saber en el cierre cuanto entro por Bre-B y como se
confirmo cada pago.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-014-01 | El medio de pago **Bre-B** se suma a efectivo, transferencia y datafono. El dueno configura en el panel la llave Bre-B y, si quiere, sube la imagen del QR; la caja los muestra al cobrar. | HU-014-01 | Alta |
| RF-014-02 | Al elegir Bre-B, el pago queda "esperando" con su valor. Un SMS del banco con ese valor, recibido despues de iniciar la espera y dentro de 15 minutos, lo confirma solo. Un SMS confirma un solo pago. | HU-014-01 | Alta |
| RF-014-03 | Si hay dos pagos esperando el mismo valor, el SMS confirma el mas antiguo y la caja lo muestra para que el cajero lo revise. | HU-014-01 | Media |
| RF-014-04 | El cajero puede confirmar a mano (por ejemplo, viendo el celular del cliente) o cancelar la espera; el pago queda marcado como confirmado a mano. | HU-014-01 | Alta |
| RF-014-05 | La lectura de SMS funciona en la caja Android que tiene la SIM o en un celular Android emparejado con la caja principal (spec 011) que se la reenvia. La app pide el permiso de SMS solo cuando el dueno la activa. | HU-014-02 | Alta |
| RF-014-06 | El dueno configura en el panel los remitentes permitidos (codigos cortos de su banco). Un SMS de otro remitente nunca confirma. Trae formatos de los bancos mas comunes y acepta una frase propia. | HU-014-02 | Alta |
| RF-014-07 | El cierre de caja y los reportes muestran Bre-B como medio aparte, con cuantos pagos se confirmaron por SMS y cuantos a mano. | HU-014-03 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-014-01 | Solo se guarda del SMS el remitente, el valor, la hora y los ultimos 4 caracteres de la referencia; nunca el texto completo ni el nombre de quien paga. | Prueba |
| RNF-014-02 | Cobrar sigue funcionando sin internet y sin SMS: la confirmacion manual siempre esta disponible. | Prueba |

## 6. Modelo conceptual

- Metodo de pago `breb` con confirmacion `sms` o `manual`.
- Configuracion del comercio: llave, imagen del QR, remitentes y frase.

## 7. Criterios de aceptacion

### CA-014-01 · Confirmacion por SMS (RF-014-02)

- **Dado** la mesa 4 por $58.000 cobrada por Bre-B y esperando
- **Cuando** llega del remitente permitido "Recibiste $58.000 por Bre-B..."
- **Entonces** el pago queda confirmado por SMS, el pedido cobrado y sale el
  recibo.

### CA-014-02 · Remitente falso (RF-014-06)

- **Dado** un pago esperando $58.000
- **Cuando** llega un SMS con ese valor de un numero no permitido
- **Entonces** el pago sigue esperando.

## 8. Consideraciones de seguridad y privacidad

- Un SMS se puede falsificar. Defensa: lista de remitentes, valor exacto,
  ventana de 15 minutos, un SMS por pago y marca visible en el cierre de
  los pagos confirmados por SMS. El dueno sigue pudiendo revisar en su
  banco.
- El permiso de SMS es sensible: se pide solo al activar la funcion, se
  explica para que es y nada del SMS sale del local salvo los datos de
  RNF-014-01.
- La app se instala por fuera de Play Store (ADR 0006); si algun dia se
  publica ahi, Google exige justificar el permiso de SMS.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-014-01 | ¿Que banco usa el piloto para Bre-B y como es su SMS? | Ronaldo | Abierta: mientras tanto, formatos comunes y frase configurable |
| PA-014-02 | Costos por transaccion y quien los asume. | Ronaldo | Resuelta 2026-12-11: el dinero va directo a la cuenta del comercio; el POS no interviene ni cobra comision. Lo que cobre el banco es entre el comercio y su banco |

## 10. Cambios al implementar

- La espera vive **en memoria** de la caja. Si la app se cierra con un cobro
  esperando, el pedido sigue abierto y se cobra de nuevo (o se confirma a
  mano). Asi no hay un estado "a medio cobrar" en la base ni en la nube.
- Al cobrar, la caja guarda el pago con `confirmation` (`sms` o `manual`) y,
  si fue por SMS, `sms_sender`, `sms_received_at` y `sms_reference` (4
  caracteres). La nube guarda lo mismo en `payments` y el turno del panel
  muestra "N por SMS · M a mano".
- "Un SMS confirma un solo pago" se revisa dos veces: en memoria por huella
  (remitente, valor, hora, referencia) y en la base, por si la app se
  reinicio con el SMS ya usado.
- Se acepta un minuto de diferencia entre el reloj del banco y el de la
  caja: un SMS fechado hasta 60 s antes de empezar la espera tambien cuenta.
- Los formatos que se reconocen son palabras de dinero que **entra**
  ("recibiste", "te enviaron", "abono", "pago recibido"...) y se descartan
  las de dinero que sale ("enviaste", "compra", "retiro"...). El valor es el
  primer monto con `$`, `COP` o `pesos` delante. La frase propia del panel
  se suma a esa lista.
- El celular con la SIM puede ser cualquier celular **emparejado** con la
  caja principal (spec 011), aunque nadie entre con PIN: el reenvio usa la
  llave del equipo, no una sesion. La caja vuelve a revisar el remitente
  con su propia lista. Si la caja no responde, el celular guarda el SMS
  leido en memoria y reintenta cada 5 segundos.
- La llave y el QR no viajan al celular que reenvia: solo los remitentes y
  la frase (`GET /v1/breb`).
- El QR se guarda como PNG sin perdida y de maximo 600 px, para que se
  pueda escanear; se manda en la carta como `data:` porque la caja lo
  muestra sin internet.
- La pantalla de cobro propone el efectivo que falta mientras el cajero no
  lo toque, para no tener que restar a mano al combinar Bre-B con efectivo.
- Si el cajero sale de la pantalla de espera, un aviso en el inicio de la
  caja muestra los cobros que esperan o que se confirmaron, y desde ahi se
  vuelve a la espera.

## 11. Referencias

- Specs 003, 006, 011. ADR 0006.
