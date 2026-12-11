# 005 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

Solo la app de la caja: la nube no se entera de la impresion.

## 1. Texto (funciones puras, RNF-005-02)

- `slips.dart`: comanda por estacion, ticket del cliente (con copia y copia
  del domiciliario), pagina de prueba y vista en texto. 32 letras por linea
  en 58 mm y 48 en 80 mm; la comanda va en letra doble.
- `escpos.dart`: convierte las lineas en bytes ESC/POS (reinicio, tabla
  WPC1252, negrita, letra doble, avance, corte parcial y cajon).

## 2. Impresoras

- `PrinterConfig` y `PrinterStore`: nombre, conexion (red o USB compartida
  en Windows), direccion, puerto, ancho, si imprime tickets, estaciones,
  cajon y copia del domiciliario. Se guardan como JSON en `settings`.
- `SystemPrinterTransport`: socket TCP con tiempo limite de 4 segundos, o
  archivo `\\localhost\NOMBRE` en Windows. Cualquier falla sale como
  `PrinterUnavailable`.
- `PrintService`: nunca lanza; devuelve una lista de `PrintFailure`, cada una
  con su reintento.

## 3. Pantallas

- Impresoras (solo el dueno): lista, formulario, pagina de prueba y quitar.
- Pedido: al enviar a cocina imprime la tanda; "Reimprimir comanda" saca las
  tandas enviadas como copia.
- Cobro: imprime la tanda pendiente y el ticket despues de guardar el cobro.
- Cobrados del turno: reimprimir ticket (COPIA) y copiar el texto.
- `printInBackground`: la impresion corre aparte (RNF-005-01) y una falla
  muestra un aviso con "Reintentar" (RF-005-08).

## 4. Pruebas

| Capa | Que |
| --- | --- |
| Unitarias | comanda, ticket, copia del domiciliario, pagina de prueba, anchos, bytes ESC/POS, tildes |
| Servicio | CA-005-01 por estacion, CA-005-02 apagada y reintento, cajon, copia, transporte TCP real contra un socket local |
| Base | migracion del esquema 5 al 6 |
| Widgets | configurar, probar, editar y quitar impresora; imprimir al enviar, al cobrar, reintentar, reimprimir y copiar |
