# 002 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- Tablas `stations`, `categories`, `products`, `modifier_groups`,
  `modifier_options` y el pivote `product_modifier_group`, todas con ULID y
  `merchant_id` (menos el pivote). Precios `unsignedInteger`.
- `merchants.menu_version`: entero que sube con cada cambio. Lo suben el
  trait `BumpsMenuVersion` (eventos `saved` y `deleted`), el pivote
  `ProductModifierGroup` al asignar o quitar adicionales y el reordenar del
  panel (`BumpsMenuOnReorder`), que actualiza posiciones sin eventos.
- Panel: Carta > Categorias, Productos (duplicar, reordenar, agotado),
  Adicionales (grupo con opciones en un repetidor) y Estaciones.
- API: `GET /api/v1/menu?since=N` (`MenuSnapshot`). Contrato y ejemplos en
  `docs/contracts/`.

## 2. App

- Esquema 2 de drift: `stations`, `categories`, `products`,
  `modifier_groups`, `modifier_options`, `product_modifier_groups`,
  `sold_out_overrides` y `outbox.staff_id`. Migracion probada desde el 1.
- `MenuRepository.apply` reemplaza la carta en una transaccion.
  `MenuRepository.load` arma la carta con el agotado mas reciente entre la
  nube y la caja.
- `MenuRepository.setSoldOut` guarda el cambio local y el evento con
  `EventRecorder` en la misma transaccion. Los ULID los hace `UlidGenerator`
  (monotono por milisegundo).
- `MenuSync` pide la carta desde la version local. `SyncLoop` corre al
  arrancar y cada minuto desde `main`; la sesion llama primero a bootstrap y
  despues a la carta.
- Pantalla "Carta y agotados" desde el inicio de la caja.

## 3. Pruebas

| Capa | Que |
| --- | --- |
| Nube feature | API de carta, versiones, inactivos, aislamiento, contrato |
| Nube panel | categorias, estaciones, productos, adicionales, duplicar, reordenar |
| Nube arquitectura | sin `float`, `double` ni `decimal` en migraciones |
| App | aplicar, falla a la mitad, agotado local contra nube, sincronizacion, migracion, ULID, flujo en widgets |
| App arquitectura | sin `RealColumn` ni precios `double` |
