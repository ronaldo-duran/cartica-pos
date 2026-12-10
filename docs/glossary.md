# Glosario

El codigo va en ingles y la interfaz en espanol. Esta tabla fija las
traducciones para que no se inventen sinonimos.

| Espanol | Ingles | Nota |
| --- | --- | --- |
| comercio | merchant | La cuenta que paga el POS |
| caja | register | Un dispositivo registrado, con prefijo y token |
| turno de caja | shift | De la apertura al cierre de una caja |
| apertura de caja | shift opening | Lleva la base en efectivo |
| cierre de caja | shift closing | Efectivo contado y cuadre |
| base | opening float | Efectivo con el que abre la caja |
| carta | menu | Categorias, productos y adicionales |
| adicional | modifier | Opcion dentro de un grupo de adicionales |
| grupo de adicionales | modifier group | Con minimo y maximo |
| agotado | sold out | Se puede marcar sin internet |
| pedido | order | Se reconstruye a partir de sus eventos |
| comanda | kitchen ticket | Lo que se imprime para la cocina |
| ticket | receipt | Lo que se entrega al cliente |
| anulacion | void | Siempre con motivo; nunca borra |
| evento | event | Hecho inmutable con ULID |
| bandeja de salida | outbox | Eventos pendientes de subir |
| sincronizar | sync | |
| mesa, mostrador, para llevar, domicilio | table, counter, takeaway, delivery | Tipos de pedido |
| datafono | card terminal | Externo en la fase 1 |
| panel | dashboard | El panel web del dueno |
| nube | cloud | El servidor Laravel |
