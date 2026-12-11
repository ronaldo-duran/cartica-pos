<?php

declare(strict_types=1);

namespace App\Actions\Menu;

use App\Models\Product;
use Illuminate\Support\Facades\DB;

/**
 * Duplica un producto con sus adicionales, inactivo y al final de su
 * categoria (RF-002-04), para que el dueno lo ajuste antes de venderlo.
 */
final readonly class DuplicateProduct
{
    public function handle(Product $product): Product
    {
        return DB::transaction(function () use ($product): Product {
            $copy = $product->replicate(['is_sold_out', 'sold_out_changed_at']);
            $copy->name = mb_substr($product->name.' (copia)', 0, 120);
            $copy->is_active = false;
            $copy->is_sold_out = false;
            $max = Product::query()->where('category_id', $product->category_id)->max('position');
            $copy->position = (is_numeric($max) ? (int) $max : 0) + 1;
            $copy->save();

            $position = 0;
            foreach ($product->modifierGroups as $group) {
                $copy->modifierGroups()->attach($group->id, ['position' => $position++]);
            }

            return $copy;
        });
    }
}
