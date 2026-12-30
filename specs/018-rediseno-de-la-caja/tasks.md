# 018 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-018-01 | Tema, colores de estado, letra e isotipo | RF-018-01, RNF-018-02, RNF-018-05 | Hecha | Prueba de contraste y de arquitectura |
| T-018-02 | Navegacion fija segun el ancho y el rol | RF-018-02, CA-018-06 | Hecha | Prueba de widget por rol |
| T-018-03 | Mesas con plano, cuadricula y pedidos abiertos | RF-018-03, RF-018-04, CA-018-01 | Hecha | `floor_flow_test.dart` y prueba nueva |
| T-018-04 | Aviso de conexion | RF-018-09, CA-018-04, RNF-018-06 | Hecha | Prueba de widget sin red |
| T-018-05 | Pedido con categorias, busqueda y conteos | RF-018-05, RF-018-06, CA-018-02 | Hecha | `order_flow_test.dart` y prueba nueva |
| T-018-06 | Adicionales con el total en el boton | RF-018-01 | Hecha | `order_flow_test.dart` |
| T-018-07 | Cobro con teclado, atajos y vueltas; espera Bre-B | RF-018-07, RF-018-08, CA-018-03 | Hecha | Unitaria de atajos y `breb_flow_test.dart` |
| T-018-08 | Turno, cobrados y movimientos | RF-018-10 | Hecha | `shift_flow_test.dart` |
| T-018-09 | Cierre con diferencias al contar y pedidos abiertos | RF-018-11, CA-018-05 | Hecha | `shift_flow_test.dart` |
| T-018-10 | PIN, vincular, carta, impresoras y caja principal | RF-018-01 | Hecha | `flow_test.dart` |
| T-018-11 | Celular del mesero | RF-018-13 | Hecha | `waiter_flow_test.dart` |
| T-018-12 | Tildes y trato de "tu" en los textos | RF-018-12 | Hecha | `architecture_test.dart` |
| T-018-13 | Tamanos de pantalla y botones de 48 dp | RNF-018-01, RNF-018-03 | Hecha | `order_design_test.dart` y `shift_design_test.dart` |
| T-018-14 | Actualizar la demo de Windows y probar en Android | RNF-018-04 | Pendiente | Manual, con Ronaldo |

## Cambios al implementar

- **RF-018-02.** En pantallas angostas la barra de abajo se esconde dentro de
  un pedido o un cobro, para dejarle el espacio al teclado y a la lista.
- **RF-018-03.** Mesas se actualiza sola cada 5 segundos: los meseros abren
  pedidos y piden cuentas desde el celular, y ahora es la pantalla de inicio.
- **RF-018-04.** Los pedidos que no caben en la cuadricula (domicilios y mesas
  que no estan dibujadas) salen debajo, en "Fuera del plano".
- **RF-018-09.** El aviso cuenta ventas, no eventos: `LocalStore` suma
  `pendingSales()`, que cuenta los `order.paid` sin subir. Es lo unico que se
  agrega fuera de `ui/`; los eventos no cambian. RF-004-07 se mantiene: al lado
  del estado siguen los eventos pendientes y la ultima sincronizacion.
- **RF-018-05.** La busqueda mira toda la carta aunque haya una categoria
  abierta, y va al lado de las categorias para que el estado de la conexion no
  se mueva de su sitio.
- **RF-018-06.** En el celular la lista del pedido se abre desde abajo ("Ver
  pedido"), con las mismas acciones que en la version ancha.
- **RF-018-07.** Tocar un medio le pone lo que falta por pagar. Si ya se habia
  escrito un valor en otro, el pago se divide; si no, pasa completo. El boton
  dice "Cobrar e imprimir" solo si hay una impresora de tickets.
- **RF-018-01.** El mesero entra con el mismo teclado de PIN de la caja, en vez
  de un campo de texto.
- **RF-018-07.** Los avisos cortos ya no salen encima de los botones: en
  pantalla ancha van abajo a la izquierda y en el celular por encima de la
  barra de cobrar y enviar.
- **RF-018-10.** En pantalla ancha los cobrados se ven de una vez en Turno; en
  el celular siguen en su propia pantalla.
- **RF-018-11.** Con pedidos abiertos el boton de cerrar queda apagado hasta
  cobrarlos o pasarlos. La diferencia se dice con palabras: "Cuadra", "Faltan"
  o "Sobran".
- **RF-018-13.** En el celular la lista del pedido se abre en la misma pantalla
  y "volver" regresa a la carta, no a las mesas.
