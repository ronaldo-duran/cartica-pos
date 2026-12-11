<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\Merchant;
use App\Models\ModifierGroup;
use App\Models\ModifierOption;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<ModifierGroup>
 */
class ModifierGroupFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'merchant_id' => Merchant::factory(),
            'name' => 'Salsas',
            'min_choices' => 0,
            'max_choices' => 2,
        ];
    }

    /**
     * @param  array<string, int>  $options  nombre => precio
     */
    public function withOptions(array $options): static
    {
        return $this->afterCreating(function (ModifierGroup $group) use ($options): void {
            $position = 0;
            foreach ($options as $name => $price) {
                ModifierOption::query()->create([
                    'merchant_id' => $group->merchant_id,
                    'modifier_group_id' => $group->id,
                    'name' => $name,
                    'price' => $price,
                    'position' => $position++,
                ]);
            }
        });
    }
}
