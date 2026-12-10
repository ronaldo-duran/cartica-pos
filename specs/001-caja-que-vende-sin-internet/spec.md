# 001 · Caja que vende sin internet

- **Estado:** Borrador
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-09
- **Depende de:** constitucion 0.1.0, ADR 0001, 0002, 0004, 0006

> Esta spec describe **que** debe pasar y **por que**. El como vive en
> `plan.md`, que se escribe cuando esta spec quede aprobada.

## 1. Resumen

Un comercio de comida instala la app en el celular, la tablet o el PC que ya
tiene, carga su carta (o la trae de Cartica), toma pedidos, cobra, imprime la
comanda y cierra caja, **con o sin internet**. El dueno ve las ventas del dia
desde el panel web. Es la primera version que se le entrega al comercio
piloto.

## 2. Objetivos

- El comercio piloto vende un dia completo con el POS, incluido un corte de
  internet, sin perder ni duplicar una venta.
- Un comercio nuevo pasa de crear la cuenta a su primera venta en menos de 15
  minutos, con su carta importada de Cartica.
- El cierre de caja cuadra por medio de pago en menos de 2 minutos.

### Fuera de alcance

- Pantallas de cocina coordinadas sin internet y ruteo de comandas por
  estacion (fase posterior, ADR 0002 punto 8).
- Meseros tomando pedidos desde su celular.
- iPhone y iPad (ADR 0006).
- Inventario, recetas y compras.
- Pagos integrados (datafono conectado, pasarela) y facturacion electronica
  DIAN.
- Pedidos de la carta de Cartica entrando a la caja (cambia el principio 7 de
  la constitucion de Cartica).
- Propinas, descuentos por cupon y division de cuentas.

## 3. Historias de usuario

### HU-001-01 · Crear la cuenta del comercio

Como **dueno** quiero crear la cuenta de mi comercio en el panel web para
empezar a usar el POS.

### HU-001-02 · Tener la carta lista

Como **dueno** quiero traer mi carta de Cartica o crearla en el panel para no
digitarla dos veces.

### HU-001-03 · Registrar mis equipos y mi gente

Como **dueno** quiero registrar cada caja y darle a cada persona un PIN y un
rol para saber quien vendio que.

### HU-001-04 · Abrir caja

Como **cajero** quiero abrir caja con la base en efectivo para empezar el
turno.

### HU-001-05 · Tomar un pedido

Como **cajero** quiero armar un pedido con productos y adicionales, para mesa,
mostrador, para llevar o domicilio, para atender rapido.

### HU-001-06 · Cobrar

Como **cajero** quiero registrar el pago en efectivo, transferencia o datafono
para cerrar la venta y saber cuanto devolver.

### HU-001-07 · Imprimir comanda y ticket

Como **cajero** quiero que la comanda salga para la cocina y el ticket para el
cliente, aunque no haya internet.

### HU-001-08 · Anular

Como **cajero** quiero anular un pedido o un item con un motivo para corregir
un error sin borrar la historia.

### HU-001-09 · Cerrar caja

Como **cajero** quiero cerrar caja contando el efectivo para entregar el turno
cuadrado.

### HU-001-10 · Vender sin internet

Como **cajero** quiero seguir vendiendo cuando se cae el internet para no
perder clientes.

### HU-001-11 · Ver el dia

Como **dueno** quiero ver desde el panel web las ventas, los productos mas
vendidos y los cierres para controlar el negocio sin estar en el local.

### HU-001-12 · Publicar en Cartica

Como **dueno** quiero que mi carta y mis agotados se vean en Cartica sin
editarlos dos veces.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-001-01 | El dueno crea la cuenta del comercio en el panel web con nombre, correo verificado y contrasena, y acepta terminos y politica de datos. | HU-001-01 | Alta |
| RF-001-02 | El panel permite crear categorias, productos (nombre, precio en pesos enteros, categoria, activo, orden) y grupos de adicionales con minimo, maximo y precio por opcion. | HU-001-02 | Alta |
| RF-001-03 | El dueno puede importar una sola vez la carta de su comercio en Cartica con el token que genera alla (ADR 0004). | HU-001-02 | Alta |
| RF-001-04 | El dueno registra cajas con un nombre y un prefijo (`C1`); cada caja se vincula con un codigo de un solo uso y recibe su propio token revocable. | HU-001-03 | Alta |
| RF-001-05 | El dueno crea usuarios de caja con nombre, PIN de 4 a 6 digitos y rol (dueno, cajero, cocina). | HU-001-03 | Alta |
| RF-001-06 | Un cajero abre caja con la base en efectivo; no se puede vender sin caja abierta. | HU-001-04 | Alta |
| RF-001-07 | El cajero arma un pedido eligiendo tipo (mesa con numero, mostrador, para llevar, domicilio), productos, cantidades, adicionales validados por minimo y maximo, y una nota por item. | HU-001-05 | Alta |
| RF-001-08 | Un pedido a domicilio pide nombre, telefono y direccion; los demas tipos no piden datos del cliente. | HU-001-05 | Media |
| RF-001-09 | El pedido muestra el total calculado en la caja, en pesos enteros, con los adicionales incluidos. | HU-001-05 | Alta |
| RF-001-10 | El cobro admite efectivo (con calculo de vueltas), transferencia y datafono externo, y la combinacion de varios en un mismo pedido. | HU-001-06 | Alta |
| RF-001-11 | Cada pedido recibe un numero visible con el prefijo de la caja y una secuencia propia de esa caja. | HU-001-05 | Alta |
| RF-001-12 | La app imprime la comanda y el ticket en una impresora termica ESC/POS de 58 u 80 mm por Bluetooth, red o USB, configurada en cada caja. | HU-001-07 | Alta |
| RF-001-13 | Si no hay impresora, el pedido se puede completar igual y el ticket se puede compartir como imagen. | HU-001-07 | Media |
| RF-001-14 | Anular un pedido o un item exige motivo y rol de dueno o cajero; queda como evento y nunca borra lo anterior. | HU-001-08 | Alta |
| RF-001-15 | El cierre de caja pide el efectivo contado y muestra esperado, contado y diferencia por medio de pago. | HU-001-09 | Alta |
| RF-001-16 | Todo lo anterior, desde la apertura hasta el cierre, funciona sin conexion a internet (ADR 0002). | HU-001-10 | Alta |
| RF-001-17 | Cada operacion de venta se guarda como evento con ULID en la caja y se sincroniza con la nube cuando hay conexion, sin duplicar si se envia dos veces. | HU-001-10 | Alta |
| RF-001-18 | La caja descarga la carta por versiones al conectarse y la usa aunque se quede sin internet. | HU-001-10 | Alta |
| RF-001-19 | Sin internet, la caja puede marcar un producto agotado o disponible; al sincronizar gana el cambio mas reciente. | HU-001-10 | Media |
| RF-001-20 | La caja muestra siempre si esta en linea, cuantos eventos tiene pendientes y hace cuanto sincronizo; avisa si pasan mas de 24 horas sin sincronizar. | HU-001-10 | Alta |
| RF-001-21 | El panel muestra por dia y por rango: ventas totales, ventas por medio de pago, productos mas vendidos, anulaciones con motivo y cierres de caja con su diferencia. | HU-001-11 | Alta |
| RF-001-22 | La nube publica la carta en Cartica al cambiarla y los agotados al instante, si el comercio conecto Cartica. | HU-001-12 | Media |
| RF-001-23 | La app consulta en la nube la version minima y la ultima, ofrece actualizar y bloquea solo si su version ya no puede sincronizar (ADR 0006). | HU-001-10 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-001-01 | Un pedido de 3 productos con adicionales se arma y se cobra en menos de 20 segundos por un cajero entrenado. | Prueba con el comercio piloto |
| RNF-001-02 | La app funciona en Android 10 o superior con 3 GB de RAM y en Windows 10 o superior. | Equipo de prueba en cada plataforma |
| RNF-001-03 | Ningun evento se pierde ni se duplica al cortar la red en cualquier punto de la sincronizacion. | Prueba automatizada de cortes |
| RNF-001-04 | Dos cajas vendiendo sin internet al mismo tiempo nunca repiten un numero visible de pedido. | Prueba automatizada |
| RNF-001-05 | Un comercio nunca recibe ni envia datos de otro por la sincronizacion ni por la API. | Pruebas de seguridad (IDOR) en la nube |
| RNF-001-06 | La caja guarda al menos 30 dias de ventas sin internet sin degradarse. | Prueba de carga local |
| RNF-001-07 | El token de la caja vive en el almacenamiento seguro del sistema operativo. | Revision de codigo y prueba |

## 6. Modelo conceptual

- **Comercio:** la cuenta. Tiene usuarios, cajas, carta y, opcionalmente, una
  conexion con Cartica.
- **Usuario:** persona con rol. El dueno entra al panel web; todos entran a la
  caja con su PIN.
- **Caja:** un dispositivo registrado, con prefijo y token propios.
- **Carta:** categorias, productos y grupos de adicionales, con un numero de
  version.
- **Turno de caja:** de la apertura al cierre en una caja, con su base y su
  cuadre.
- **Pedido:** pertenece a un turno; tiene tipo, items con adicionales, pagos y
  posibles anulaciones. Se reconstruye a partir de sus eventos.
- **Evento:** el hecho inmutable que sube de la caja a la nube.

## 7. Criterios de aceptacion

### CA-001-01 · Vender sin internet (RF-001-16, RF-001-17)

- **Dado** una caja abierta que pierde la conexion
- **Cuando** el cajero toma, cobra e imprime cinco pedidos
- **Entonces** los cinco quedan pendientes en la caja, y al volver la conexion
  aparecen una sola vez en el reporte del panel.

### CA-001-02 · Reenvio sin duplicar (RF-001-17)

- **Dado** una sincronizacion que se corta despues de que la nube recibio los
  eventos pero antes de que la caja lo supiera
- **Cuando** la caja vuelve a enviarlos
- **Entonces** la nube no duplica ninguno.

### CA-001-03 · Dos cajas offline (RF-001-11)

- **Dado** dos cajas `C1` y `C2` sin internet
- **Cuando** cada una vende diez pedidos
- **Entonces** sus numeros son `C1-0001` a `C1-0010` y `C2-0001` a `C2-0010`,
  sin choques.

### CA-001-04 · Cuadre de caja (RF-001-10, RF-001-15)

- **Dado** un turno con base de 50.000, ventas en efectivo por 120.000 y en
  transferencia por 80.000
- **Cuando** el cajero cierra contando 168.000 en efectivo
- **Entonces** el cierre muestra esperado 170.000, contado 168.000 y diferencia
  de -2.000 en efectivo, y 80.000 en transferencia.

### CA-001-05 · Anulacion sin borrar (RF-001-14)

- **Dado** un pedido cobrado
- **Cuando** el cajero lo anula con el motivo "cliente se fue"
- **Entonces** el pedido aparece anulado con su motivo en el reporte y no
  suma en las ventas.

### CA-001-06 · Adicionales validados (RF-001-07)

- **Dado** un producto con un grupo "Salsas" de minimo 1 y maximo 2
- **Cuando** el cajero intenta agregarlo sin salsa o con tres
- **Entonces** la caja no lo deja agregar y dice por que.

### CA-001-07 · Carta importada de Cartica (RF-001-03)

- **Dado** un comercio con carta en Cartica
- **Cuando** pega en el panel el token generado en Cartica
- **Entonces** sus categorias, productos y adicionales aparecen en el POS con
  los mismos precios.

### CA-001-08 · Caja revocada (RF-001-04)

- **Dado** una caja cuyo token fue revocado desde el panel
- **Cuando** intenta sincronizar
- **Entonces** la nube la rechaza y la caja avisa que debe vincularse de
  nuevo, sin borrar los eventos pendientes.

## 8. Consideraciones de seguridad y privacidad

- Datos personales: nombre, correo y contrasena del dueno; nombre y PIN de los
  usuarios de caja; nombre, telefono y direccion del cliente solo en
  domicilios. El POS trata los datos del cliente como encargado del comercio.
- Aislamiento por comercio en cada consulta de la nube, con pruebas de IDOR en
  la API de sincronizacion.
- Tokens de caja con hash en la nube, revocables, con limite de peticiones. El
  PIN se guarda con hash en la caja y en la nube.
- Mientras el repositorio sea publico (ADR 0003): datos de ejemplo inventados
  y ningun secreto.
- Se necesitan terminos y politica de datos propios del POS, revisados por un
  abogado antes del piloto.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-001-01 | ¿Que tipo de comercio es el piloto, cuantas cajas tiene y como le llega hoy el pedido a la cocina? | Ronaldo | Abierta |
| PA-001-02 | ¿Que equipos tiene el piloto (Android, Windows) y que impresora (modelo y conexion)? | Ronaldo | Abierta |
| PA-001-03 | ¿Las fotos de producto se suben en el POS y viajan a Cartica, o se siguen subiendo en Cartica? | Ronaldo | Abierta |
| PA-001-04 | ¿Como se llama el producto para el comercio: "Cartica POS", "Cartica Caja" u otro? | Ronaldo y Laura | Abierta |
| PA-001-05 | ¿El POS se cobra aparte o va incluido en un plan de Cartica? ¿Cuanto? | Ronaldo y Laura | Abierta |
| PA-001-06 | ¿Se necesita propina o servicio voluntario en el ticket desde la fase 1? | Ronaldo | Abierta |
| PA-001-07 | ¿Que VPS y que dominio usa la nube del POS? | Ronaldo | Abierta |

## 10. Referencias

- Constitucion: `.specify/memory/constitution.md`.
- ADR 0001 a 0006 en `docs/adr/`.
- Documento de arquitectura del POS (Claude Doc, fuera del repositorio).
- Spec de la API de integracion en `cartica-online` (pendiente).
