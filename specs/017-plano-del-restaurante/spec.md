# 017 · Plano del restaurante

- **Estado:** Implementada (Ronaldo la pidio el 2026-12-11)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-11
- **Depende de:** 002, 003

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El dueno dibuja en el panel la forma de su restaurante (salones, paredes,
barra, puertas) y pone cada mesa en su lugar. La caja y los meseros ven ese
plano y abren una mesa tocandola, en vez de escribir su numero.

## 2. Objetivos

- Armar el plano de un restaurante de 20 mesas toma menos de 15 minutos.
- En la caja, el estado de todas las mesas se entiende de un vistazo: libre,
  ocupada o con la cuenta pedida.

### Fuera de alcance

- Reservas.
- Unir o dividir mesas (una mesa ocupada se mueve de pedido con la spec 012).
- Dibujos libres a mano alzada: el plano se arma con figuras.

## 3. Historias de usuario

### HU-017-01 · Dibujar el local

Como **dueno** quiero dibujar mis salones y poner las mesas donde estan para
que el personal las encuentre igual que en el local.

### HU-017-02 · Abrir una mesa desde el plano

Como **cajero o mesero** quiero tocar la mesa en el plano para abrir o seguir
su pedido.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-017-01 | El dueno crea uno o varios salones (por ejemplo "Salon" y "Terraza"), cada uno con su ancho y alto en una cuadricula. | HU-017-01 | Alta |
| RF-017-02 | En cada salon el dueno agrega mesas (nombre, puestos, forma cuadrada, redonda o rectangular) y elementos fijos (pared, barra, puerta, cocina, bano, planta) y los arrastra y cambia de tamano sobre la cuadricula. | HU-017-01 | Alta |
| RF-017-03 | El nombre de la mesa es unico en el comercio y no se puede borrar una mesa con un pedido abierto en la nube; se puede desactivar. | HU-017-01 | Media |
| RF-017-04 | El plano viaja a la caja con la carta (sube su version) y funciona sin internet. | HU-017-02 | Alta |
| RF-017-05 | La caja muestra el plano por salon con cada mesa en color segun su estado: libre, ocupada (con total y minutos) o cuenta pedida. Tocar una mesa libre abre un pedido de mesa; tocar una ocupada abre su pedido. | HU-017-02 | Alta |
| RF-017-06 | Si el comercio no tiene plano, la caja sigue pidiendo el numero de la mesa como en la spec 003. | HU-017-02 | Alta |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-017-01 | El plano se ve completo en un celular de 360 px y en una pantalla de 1920 px, escalado sin perder proporcion. | Prueba de widget |
| RNF-017-02 | Guardar el plano es atomico: o queda todo o nada. | Prueba |

## 6. Modelo conceptual

- **Salon**: nombre, posicion, ancho y alto en celdas.
- **Mesa**: salon, nombre, puestos, forma, x, y, ancho, alto, activa.
- **Elemento**: salon, tipo, etiqueta opcional, x, y, ancho, alto.

## 7. Criterios de aceptacion

### CA-017-01 · Dibujar y ver (RF-017-02, RF-017-04)

- **Dado** que el dueno pone la mesa "4" junto a la ventana y guarda
- **Cuando** la caja sincroniza la carta
- **Entonces** la caja ve la mesa "4" en el mismo lugar del plano.

### CA-017-02 · Abrir desde el plano (RF-017-05)

- **Dado** la mesa "4" libre
- **Cuando** el cajero la toca
- **Entonces** se abre un pedido de mesa "4" y la mesa pasa a ocupada.

## 8. Consideraciones de seguridad y privacidad

- El plano es del comercio: aislamiento por comercio como el resto de la
  carta.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-017-01 | ¿El mesero ve todas las mesas o solo las suyas? | Ronaldo | Resuelta 2026-12-11 (recomendado): todas, con el nombre de quien la atiende |

## 10. Cambios al implementar

- La mesa se cruza con su pedido por el **nombre** (`table_label`), sin
  comparar mayusculas: los pedidos de la spec 003 ya guardan ese texto y asi
  una mesa escrita a mano tambien aparece ocupada en el plano.
- En la caja el plano se guarda como un JSON dentro de la misma transaccion
  de la carta (ajuste `menu_floor`), sin tablas nuevas en SQLite: la caja no
  lo edita y siempre llega entero.
- La carta solo lleva las mesas **activas**. Una mesa desactivada desaparece
  del plano, pero su pedido abierto sigue en la lista de pedidos.
- Debajo del plano sigue el campo para escribir la mesa: sirve para una mesa
  improvisada (por ejemplo "Barra 2") sin tocar el panel.
- Guardar renombra primero todas las mesas a un nombre temporal para poder
  intercambiar dos nombres en el mismo guardado.
- El estado "cuenta pedida" se pinta con la spec 012, que es la que trae ese
  evento.
- La celda se escala al ancho disponible con un tope de 56 px para que en una
  pantalla de 1920 px el plano no se vuelva enorme.

## 11. Referencias

- Spec 003 (pedido de mesa), spec 012 (meseros).
