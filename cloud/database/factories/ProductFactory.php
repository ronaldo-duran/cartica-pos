<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\Category;
use App\Models\Product;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Product>
 */
class ProductFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'category_id' => Category::factory(),
            'merchant_id' => fn (array $attributes): mixed => Category::query()->withoutGlobalScopes()->whereKey($attributes['category_id'])->value('merchant_id'),
            'name' => fake()->randomElement(['Empanada', 'Arepa', 'Hamburguesa', 'Limonada']),
            'price' => fake()->numberBetween(2, 40) * 500,
            'position' => 0,
            'is_active' => true,
        ];
    }

    public function soldOut(): static
    {
        return $this->state(fn (): array => ['is_sold_out' => true]);
    }
}
