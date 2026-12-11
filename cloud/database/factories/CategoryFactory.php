<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\Category;
use App\Models\Merchant;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Category>
 */
class CategoryFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'merchant_id' => Merchant::factory(),
            'name' => fake()->randomElement(['Entradas', 'Platos fuertes', 'Bebidas', 'Postres']),
            'position' => 0,
            'is_active' => true,
        ];
    }
}
