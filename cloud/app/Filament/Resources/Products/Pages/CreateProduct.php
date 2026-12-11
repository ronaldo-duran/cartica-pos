<?php

declare(strict_types=1);

namespace App\Filament\Resources\Products\Pages;

use App\Filament\Resources\Products\ProductResource;
use App\Models\Product;
use App\Models\RecipeLine;
use App\Support\Inventory\Inventory;
use Filament\Resources\Pages\CreateRecord;

class CreateProduct extends CreateRecord
{
    protected static string $resource = ProductResource::class;

    /**
     * Con receta nueva, el producto se agota si le falta un insumo
     * (RF-016-06).
     */
    protected function afterCreate(): void
    {
        $product = $this->getRecord();

        if ($product instanceof Product) {
            app(Inventory::class)->refreshAvailability(
                $product->merchant_id,
                array_values($product->recipeLines()->get()->map(fn (RecipeLine $line): string => $line->supply_id)->all()),
            );
        }
    }
}
