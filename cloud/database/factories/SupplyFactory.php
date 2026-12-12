<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Enums\SupplyUnit;
use App\Models\Merchant;
use App\Models\Supply;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Supply>
 */
class SupplyFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'merchant_id' => Merchant::factory(),
            'name' => 'Insumo '.fake()->unique()->numberBetween(1, 999_999),
            'unit' => SupplyUnit::Unit,
            'min_stock' => 0,
            'blocks_products' => true,
            'is_active' => true,
        ];
    }
}
