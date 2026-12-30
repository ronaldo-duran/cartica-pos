# 018 · Rediseno de la caja

- **Estado:** Aprobada (Ronaldo, 2026-12-30)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-30
- **Depende de:** 001, 002, 003, 006, 011, 012, 014, 017

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

La caja funciona, pero se ve generica: botones pequenos centrados, mucho
espacio vacio y casi todo a dos o tres toques. Esta spec le da a la app la
marca de Cartica y organiza sus pantallas para vender rapido. Ronaldo escogio
la alternativa A (clara, con el rojo de Cartica) entre tres propuestas el
2026-12-30.

## 2. Objetivos

- Con un turno abierto, la primera pantalla ya muestra las mesas y los pedidos
  abiertos: seguir una mesa toma un solo toque.
- Cobrar un pedido en efectivo con un billete comun toma tres toques desde el
  pedido: Cobrar, el billete, Cobrar e imprimir.
- Un cajero nuevo reconoce en que pantalla esta y si la caja tiene internet sin
  que se lo expliquen.

### Fuera de alcance

- El panel web del dueno (nube): va en otra spec si hace falta.
- Modo oscuro.
- Fotos de los productos en la caja.
- Cambios en los eventos, la sincronizacion, la API o las reglas de venta: esta
  spec solo cambia lo que se ve y como se llega a ello.

## 3. Historias de usuario

### HU-018-01 · Ver el servicio de un vistazo

Como **cajero** quiero ver las mesas y los pedidos abiertos apenas entro para
saber que atender primero.

### HU-018-02 · Tomar un pedido rapido

Como **cajero o mesero** quiero encontrar un producto por categoria o por
nombre, en botones grandes, para no hacer esperar al cliente.

### HU-018-03 · Cobrar sin escribir

Como **cajero** quiero tocar el billete que me entregan y ver las vueltas en
grande para no equivocarme.

### HU-018-04 · Confiar en la caja sin internet

Como **cajero** quiero que la caja me diga con calma que puedo seguir
vendiendo cuando se va el internet.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-018-01 | La app usa la marca de Cartica en todas sus pantallas: rojo `#d2381c`, isotipo, letra Instrument Sans y los colores de estado de la seccion 6. La letra va dentro de la app: no se descarga. | Todas | Alta |
| RF-018-02 | Con una persona adentro hay una navegacion fija con Mesas, Pedidos, Carta y Turno: al costado en pantallas anchas y abajo en las angostas. Cada rol solo ve lo que ya puede usar. | HU-018-01 | Alta |
| RF-018-03 | Con turno abierto, la app abre en Mesas: el plano (spec 017) y, al lado, los pedidos abiertos con su total y su tiempo, primero los que pidieron la cuenta y despues del mas antiguo al mas nuevo. Sin plano, muestra solo la lista. | HU-018-01 | Alta |
| RF-018-04 | En pantallas angostas las mesas se muestran como cuadricula de botones, con el mismo estado que en el plano. | HU-018-01 | Alta |
| RF-018-05 | En el pedido, los productos se filtran por categoria y se buscan por nombre, sin distinguir mayusculas ni tildes. Cada producto muestra cuantas unidades lleva el pedido. | HU-018-02 | Alta |
| RF-018-06 | El pedido separa a la vista lo que ya esta en cocina de lo que falta por enviar, y el boton de enviar dice cuantas unidades faltan. | HU-018-02 | Alta |
| RF-018-07 | El cobro muestra los medios de pago como botones, un teclado numerico en pantalla y atajos de efectivo: exacto y los tres valores redondos siguientes que cubren el total. Dividir el pago entre varios medios sigue disponible. | HU-018-03 | Alta |
| RF-018-08 | Las vueltas se ven en grande antes de confirmar el cobro. | HU-018-03 | Alta |
| RF-018-09 | El estado de la conexion esta siempre a la vista. Sin internet aparece un aviso que dice que se puede seguir vendiendo y cuantas ventas faltan por subir; nunca tapa ni bloquea la venta. | HU-018-04 | Alta |
| RF-018-10 | Turno reune los cobrados, los movimientos de efectivo, el cierre y, para el dueno, impresoras y caja principal. | HU-018-01 | Alta |
| RF-018-11 | El cierre muestra la diferencia de cada medio mientras se cuenta. Si quedan pedidos abiertos lo avisa desde el principio y ofrece pasarlos al siguiente turno (RF-006-08). | HU-018-01 | Alta |
| RF-018-12 | Los textos de la app llevan tildes y tratan de "tu" a la persona, como en Cartica. | Todas | Media |
| RF-018-13 | El celular del mesero usa el mismo diseno y las mismas piezas que la caja. | HU-018-02 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-018-01 | Todo boton mide al menos 48 x 48 dp (igual que RNF-003-02). | Prueba de widget |
| RNF-018-02 | El texto cumple contraste de 4,5:1, y ningun estado se distingue solo por color: tambien lleva texto. | Prueba de contraste y revision |
| RNF-018-03 | Ninguna pantalla se corta ni se desborda a 360 x 640, 1024 x 600, 1366 x 768 y 1920 x 1080. | Prueba de widget |
| RNF-018-04 | Agregar un producto sigue respondiendo en menos de 100 ms (RNF-003-01). | Prueba en dispositivo |
| RNF-018-05 | No se agregan paquetes: solo el archivo de la letra, con su licencia. | Revision de `pubspec.yaml` |
| RNF-018-06 | Todo el flujo redisenado funciona sin internet (constitucion, principio 1). | Pruebas existentes sin red |

## 6. Modelo conceptual

No hay entidades nuevas. Los estados se ven asi en toda la app:

| Estado | Color | Texto |
| --- | --- | --- |
| Mesa libre | Blanco con borde | "Libre" |
| Mesa ocupada | Rojo de marca | Total y tiempo |
| Cuenta pedida | Amarillo | "Pidió la cuenta" |
| Sin enviar a cocina | Tinte rojo | "Sin enviar" |
| En cocina | Gris | "En cocina" |
| En linea, cuadra, vueltas | Verde | Segun el caso |
| Sin internet | Amarillo | "Sin internet. Sigue vendiendo normal." |

Los disenos de referencia estan en [`mockups/`](./mockups). Productos y precios
son ficticios.

## 7. Criterios de aceptacion

### CA-018-01 · Entrar a trabajar (RF-018-02, RF-018-03)

- **Dado** un turno abierto y la mesa 5 con la cuenta pedida
- **Cuando** el cajero entra con su PIN
- **Entonces** ve las mesas, y la mesa 5 es la primera de los pedidos abiertos.

### CA-018-02 · Buscar un producto (RF-018-05)

- **Dado** la carta con "Limonada natural" y "Patacón"
- **Cuando** el cajero escribe "patacon"
- **Entonces** solo ve "Patacón" y al tocarlo se agrega al pedido.

### CA-018-03 · Cobrar con un billete (RF-018-07, RF-018-08)

- **Dado** un pedido de $65.000
- **Cuando** el cajero toca Cobrar y luego $100.000
- **Entonces** ve vueltas por $35.000 antes de confirmar.

### CA-018-04 · Se va el internet (RF-018-09)

- **Dado** la caja sin conexion y con 12 ventas por subir
- **Cuando** el cajero esta en Mesas
- **Entonces** ve el aviso con las 12 ventas y puede abrir una mesa, vender y
  cobrar.

### CA-018-05 · Cerrar con pedidos abiertos (RF-018-11)

- **Dado** un turno con 6 pedidos abiertos
- **Cuando** el cajero abre Cerrar turno
- **Entonces** ve el aviso con los 6 pedidos y no puede cerrar hasta cobrarlos
  o pasarlos al siguiente turno.

### CA-018-06 · Permisos iguales (RF-018-02)

- **Dado** una persona con rol cocina o mesero
- **Cuando** entra
- **Entonces** no aparece ninguna accion que su rol no tuviera antes.

## 8. Consideraciones de seguridad y privacidad

- No cambian los datos ni los permisos. La navegacion oculta lo que el rol no
  puede usar, pero los repositorios siguen validando el rol.
- La pantalla del PIN no muestra nombres del personal ni cuantos digitos tiene
  el PIN de cada uno.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-018-01 | ¿Cual de las tres alternativas? | Ronaldo | Resuelta 2026-12-30: A, clara con el rojo de Cartica |
| PA-018-02 | ¿Se redisena tambien el panel web? | Ronaldo | Abierta (recomendado: despues de la caja, en su propia spec) |

## 10. Referencias

- Specs 003, 006, 012, 014 y 017.
- Marca: tokens de `cartica-online` (`resources/css/app.css`).
