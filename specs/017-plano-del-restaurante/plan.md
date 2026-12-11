# 017 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- Tablas `dining_areas`, `dining_tables` (nombre unico por comercio) y
  `floor_elements`, con sus modelos y el aislamiento por comercio de siempre.
- `App\Support\Floor\FloorLayout`: exporta el plano como un documento y lo
  guarda entero en una transaccion. Valida tamanos, formas, tipos, que nada
  se salga del salon y que no haya nombres repetidos; no deja borrar ni
  renombrar una mesa con pedido abierto. Sube la version de la carta una vez.
- `MenuSnapshot` agrega `floor` con las mesas activas.
- Pagina "Plano y mesas" del panel (grupo Carta): editor con Alpine sobre una
  cuadricula. Se arrastra para mover, la esquina cambia el tamano, todo se
  ajusta a la celda y se guarda con un solo boton.

## 2. Caja

- `FloorArea`, `FloorTable` y `FloorElement` leen `floor` de la carta.
- `MenuRepository.apply` guarda el plano como JSON en `menu_floor`, en la
  misma transaccion; `floor()` lo devuelve.
- `FloorPlanView`: un salon a la vez (fichas si hay varios), escalado al
  ancho, mesas libres en claro y ocupadas en color con total y minutos.
- Boton "Mesas" en el turno abierto cuando hay plano; en "Nuevo pedido" de
  tipo mesa el plano va arriba del campo de texto. Tocar una libre crea el
  pedido; tocar una ocupada abre el suyo.

## 3. Contrato

- `docs/contracts/api-v1.md` y `examples/menu.json` con el campo `floor`.
