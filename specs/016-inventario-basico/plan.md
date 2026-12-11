# 016 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- Tablas `supplies`, `recipe_lines` (de producto o de opcion de adicional)
  y `stock_movements`; columnas `products.sold_out_by_stock`,
  `orders.stock_applied_at` y `orders.stock_reversed_at`.
- Modelos `Supply`, `RecipeLine` y `StockMovement` (este ultimo lanza
  excepcion al editar o borrar). Enums `SupplyUnit` y `StockMovementKind`.
- `App\Support\Inventory\Inventory`: `applySale` al procesar
  `order.paid`, `reverseSale` al anular un cobrado, `purchase`, `waste`,
  `count` y `refreshAvailability`, que agota o levanta productos y por eso
  sube la version de la carta.
- Panel, grupo Inventario: "Insumos" con existencia, aviso de minimo,
  entrada, merma, conteo y acceso al historial; "Movimientos" de solo
  lectura con filtros de insumo, tipo y fechas y descarga en CSV. La receta
  se edita en el producto y en cada opcion de adicional.
- Policies de insumos y movimientos. Datos de demostracion en el seeder.

## 2. Caja

- Nada nuevo: el agotado llega con la carta como siempre (spec 007).
