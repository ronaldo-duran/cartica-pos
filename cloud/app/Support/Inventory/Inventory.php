<?php

declare(strict_types=1);

namespace App\Support\Inventory;

use App\Enums\StockMovementKind;
use App\Models\Order;
use App\Models\Product;
use App\Models\RecipeLine;
use App\Models\StockMovement;
use App\Models\Supply;
use App\Models\User;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use InvalidArgumentException;

/**
 * Existencias de insumos (spec 016). Todo cambio es un movimiento nuevo
 * (RF-016-05); despues de cada cambio revisa que productos se agotan o
 * vuelven (RF-016-06).
 *
 * Trabaja sin el scope del comercio porque tambien corre al procesar los
 * eventos de las cajas; cada consulta filtra por `merchant_id` a mano.
 */
final class Inventory
{
    /**
     * Un pedido cobrado descuenta su receta una sola vez (RF-016-03,
     * RNF-016-02). Productos y adicionales sin receta no tocan nada
     * (RF-016-08).
     */
    public function applySale(Order $order): void
    {
        if ($order->stock_applied_at !== null) {
            return;
        }

        DB::transaction(function () use ($order): void {
            $items = $order->items()->withoutGlobalScopes()->whereNull('removed_at')->get();
            $productUnits = [];
            $optionUnits = [];

            foreach ($items as $item) {
                $productUnits[$item->product_id] = ($productUnits[$item->product_id] ?? 0) + $item->quantity;

                foreach ($item->modifiers as $modifier) {
                    $optionUnits[$modifier['option_id']] = ($optionUnits[$modifier['option_id']] ?? 0) + $item->quantity;
                }
            }

            $used = [];
            $lines = RecipeLine::query()
                ->withoutGlobalScopes()
                ->where('merchant_id', $order->merchant_id)
                ->where(function ($query) use ($productUnits, $optionUnits): void {
                    $query->whereIn('product_id', array_keys($productUnits))
                        ->orWhereIn('modifier_option_id', array_keys($optionUnits));
                })
                ->get();

            foreach ($lines as $line) {
                $units = $line->product_id !== null
                    ? ($productUnits[$line->product_id] ?? 0)
                    : ($optionUnits[(string) $line->modifier_option_id] ?? 0);
                $used[$line->supply_id] = ($used[$line->supply_id] ?? 0) + $units * $line->quantity;
            }

            $at = $order->paid_at ?? Carbon::now();

            foreach ($used as $supplyId => $quantity) {
                if ($quantity > 0) {
                    $this->record($order->merchant_id, $supplyId, StockMovementKind::Sale, -$quantity, $at, orderId: $order->id);
                }
            }

            $order->stock_applied_at = Carbon::now();
            $order->save();

            $this->refreshAvailability($order->merchant_id, array_keys($used));
        });
    }

    /**
     * Un pedido cobrado que el dueno anula devuelve lo que descontó.
     */
    public function reverseSale(Order $order): void
    {
        if ($order->stock_applied_at === null || $order->stock_reversed_at !== null) {
            return;
        }

        DB::transaction(function () use ($order): void {
            $sold = StockMovement::query()
                ->withoutGlobalScopes()
                ->where('order_id', $order->id)
                ->where('kind', StockMovementKind::Sale)
                ->get();
            $back = [];

            foreach ($sold as $movement) {
                $back[$movement->supply_id] = ($back[$movement->supply_id] ?? 0) - $movement->quantity;
            }

            $at = $order->voided_at ?? Carbon::now();

            foreach ($back as $supplyId => $quantity) {
                $this->record($order->merchant_id, $supplyId, StockMovementKind::SaleReversal, $quantity, $at, orderId: $order->id);
            }

            $order->stock_reversed_at = Carbon::now();
            $order->save();

            $this->refreshAvailability($order->merchant_id, array_keys($back));
        });
    }

    /**
     * Entrada por compra (RF-016-04).
     */
    public function purchase(Supply $supply, int $quantity, User $user, ?string $supplier = null, ?string $note = null): StockMovement
    {
        $this->requirePositive($quantity);

        return $this->change($supply, StockMovementKind::Purchase, $quantity, $user, $note, $supplier);
    }

    /**
     * Salida por merma, con motivo (RF-016-04).
     */
    public function waste(Supply $supply, int $quantity, User $user, string $reason): StockMovement
    {
        $this->requirePositive($quantity);

        return $this->change($supply, StockMovementKind::Waste, -$quantity, $user, $reason);
    }

    /**
     * Conteo fisico: deja la diferencia como ajuste (RF-016-04).
     */
    public function count(Supply $supply, int $counted, User $user, ?string $note = null): StockMovement
    {
        if ($counted < 0) {
            throw new InvalidArgumentException('Lo contado no puede ser negativo.');
        }

        return DB::transaction(fn (): StockMovement => $this->change(
            $supply,
            StockMovementKind::Count,
            $counted - $supply->stock(),
            $user,
            $note,
        ));
    }

    /**
     * Marca agotados los productos que usan un insumo que se acabo y
     * levanta los que el inventario habia agotado cuando vuelve a haber
     * (RF-016-06). Solo cuentan los insumos que "agotan productos".
     *
     * @param  list<string>  $supplyIds
     */
    public function refreshAvailability(string $merchantId, array $supplyIds): void
    {
        if ($supplyIds === []) {
            return;
        }

        $productIds = RecipeLine::query()
            ->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->whereIn('supply_id', $supplyIds)
            ->whereNotNull('product_id')
            ->pluck('product_id')
            ->unique()
            ->all();

        if ($productIds === []) {
            return;
        }

        $recipes = RecipeLine::query()
            ->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->whereIn('product_id', $productIds)
            ->get()
            ->groupBy('product_id');
        $blocking = Supply::query()
            ->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->whereIn('id', $recipes->flatten()->pluck('supply_id')->unique()->all())
            ->where('blocks_products', true)
            ->where('is_active', true)
            ->withSum('movements', 'quantity')
            ->get()
            ->keyBy('id');

        $products = Product::query()
            ->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->whereIn('id', $productIds)
            ->get();

        foreach ($products as $product) {
            $out = $recipes->get($product->id, collect())->contains(
                fn (RecipeLine $line): bool => $blocking->has($line->supply_id)
                    && $blocking->get($line->supply_id)?->stock() <= 0,
            );

            if ($out && ! $product->is_sold_out) {
                $product->is_sold_out = true;
                $product->sold_out_by_stock = true;
                $product->save();
            } elseif (! $out && $product->is_sold_out && $product->sold_out_by_stock) {
                $product->is_sold_out = false;
                $product->sold_out_by_stock = false;
                $product->save();
            }
        }
    }

    private function change(
        Supply $supply,
        StockMovementKind $kind,
        int $quantity,
        User $user,
        ?string $note = null,
        ?string $supplier = null,
    ): StockMovement {
        return DB::transaction(function () use ($supply, $kind, $quantity, $user, $note, $supplier): StockMovement {
            $movement = $this->record(
                $supply->merchant_id,
                $supply->id,
                $kind,
                $quantity,
                Carbon::now(),
                userId: $user->id,
                note: $note,
                supplier: $supplier,
            );
            $this->refreshAvailability($supply->merchant_id, [$supply->id]);

            return $movement;
        });
    }

    private function record(
        string $merchantId,
        string $supplyId,
        StockMovementKind $kind,
        int $quantity,
        Carbon $at,
        ?string $orderId = null,
        ?string $userId = null,
        ?string $note = null,
        ?string $supplier = null,
    ): StockMovement {
        return StockMovement::query()->create([
            'merchant_id' => $merchantId,
            'supply_id' => $supplyId,
            'kind' => $kind,
            'quantity' => $quantity,
            'order_id' => $orderId,
            'user_id' => $userId,
            'note' => $note === null || trim($note) === '' ? null : trim($note),
            'supplier' => $supplier === null || trim($supplier) === '' ? null : trim($supplier),
            'occurred_at' => $at,
        ]);
    }

    private function requirePositive(int $quantity): void
    {
        if ($quantity <= 0) {
            throw new InvalidArgumentException('La cantidad debe ser mayor que cero.');
        }
    }
}
