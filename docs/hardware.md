# Hardware recomendado

Lista viva de equipos para la caja. Se actualiza cuando se pruebe un modelo
real con el piloto (spec 005, T-005-11).

## Impresora termica

| Que | Recomendado | Por que |
| --- | --- | --- |
| Ancho | 80 mm | La comanda se lee mejor de lejos y el ticket cabe sin cortar nombres. 58 mm tambien funciona |
| Conexion | USB **y** Ethernet | Por red sirve en Android y en Windows. Por USB funciona en Windows compartiendo la impresora |
| Lenguaje | ESC/POS | El que entienden casi todas las termicas que se venden en Colombia |
| Corte | Automatico | La caja manda corte parcial al final de cada papel |
| Cajon | Puerto RJ11 (opcional) | Solo si el comercio usa cajon monedero (PA-005-02) |

## Como se conecta en la fase 1

- **Por red:** darle IP fija a la impresora (en el router o desde su menu),
  escribirla en la caja con el puerto 9100 y tocar "Pagina de prueba".
- **USB en Windows:** instalar el controlador de la impresora, compartirla en
  Windows (Propiedades de la impresora, pestana Compartir) con un nombre
  corto, por ejemplo `POS80`, y escribir ese nombre en la caja.
- **Bluetooth y USB en Android:** aun no. Llegan cuando el piloto tenga su
  impresora (PA-005-01).

## Equipo de la caja

| Que | Minimo | Recomendado |
| --- | --- | --- |
| Android | Android 8, 2 GB de RAM, 16 GB libres | Tablet de 10 pulgadas con Android 12 o mas, 4 GB |
| Windows | Windows 10 de 64 bits, 4 GB | Windows 11, 8 GB, disco SSD |
| Red | Wi-Fi o cable en la misma red que la impresora | Router con IP fija para la impresora |
| Energia | | Regulador o UPS pequena para el router y la impresora |

## Caja principal y meseros (specs 011 y 012)

- Un router wifi **con clave**. No necesita internet para que los meseros
  pidan.
- La caja principal con **direccion fija** en el router (reserva DHCP),
  igual que las impresoras de red. Si cambia, hay que emparejar los
  celulares otra vez.
- La caja principal con la app abierta. En Android, cargando y sin ahorro de
  bateria para Cartica POS. En Windows, la primera vez que se enciende el
  modo principal el sistema pregunta si deja usar la red: hay que aceptar
  para redes privadas.
- Celulares de meseros con Android 8 o mas. Pueden ser del comercio o de
  cada mesero; se quitan desde la caja cuando alguien se va.
- Una impresora por estacion (Parrilla, Bar, Cocina) en la misma red, y
  una de tickets en la caja para la precuenta y el ticket.

## Cobro con Bre-B por SMS (spec 014)

- El SMS del banco lo lee un **Android con la SIM** del numero que tiene
  registrado el banco del comercio. Puede ser la caja (si es Android) o un
  celular emparejado con la caja principal que se queda en el local, con
  la app abierta y cargando.
- El permiso de SMS se pide al activar el interruptor. Algunos Android
  (Xiaomi, Huawei) cierran apps en segundo plano: hay que dejar Cartica POS
  sin restriccion de bateria.
- En el panel van los remitentes del banco tal como aparecen en el SMS
  (por ejemplo un codigo corto de 5 digitos).

## Modelos probados (RF-010-08)

Se llena con el piloto (T-005-11, T-010-08). Una fila por equipo probado.

| Equipo | Tipo | Conexion | Tildes | Comanda en | Notas | Fecha |
| --- | --- | --- | --- | --- | --- | --- |
| Ninguno todavia | | | | | | |
