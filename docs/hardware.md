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

## Modelos probados

Ninguno todavia. Cuando se pruebe uno, anotar modelo, ancho, conexion,
si las tildes salen bien y cuanto tarda la comanda.
