<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\Product;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;

/**
 * `product.availability_changed`: la caja marco un producto agotado o
 * disponible (RF-002-09, ADR 0002 punto 5). Gana el cambio mas reciente,
 * con la hora de la caja corregida por su desfase.
 */
final class ProductAvailabilityChanged implements EventHandler
{
    public function rules(): array
    {
        return [
            'product_id' => ['required', 'string', 'size:26'],
            'is_sold_out' => ['required', 'boolean'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $product = Product::query()->find($event->payload['product_id'] ?? null);

        // Si el producto ya no existe, el hecho igual queda registrado.
        if (! $product instanceof Product) {
            return;
        }

        $changedAt = $event->correctedOccurredAt();

        if ($product->sold_out_changed_at !== null && $product->sold_out_changed_at->gte($changedAt)) {
            return;
        }

        $product->is_sold_out = (bool) $event->payload['is_sold_out'];
        $product->sold_out_changed_at = $changedAt;
        $product->save();
    }
}
