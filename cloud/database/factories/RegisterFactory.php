<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Models\Merchant;
use App\Models\Register;
use App\Support\Registers\Secrets;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Register>
 */
class RegisterFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'merchant_id' => Merchant::factory(),
            'name' => 'Caja '.fake()->unique()->numberBetween(1, 999),
            'prefix' => 'C'.fake()->unique()->numberBetween(1, 99),
        ];
    }

    /**
     * Caja vinculada con el token dado.
     */
    public function linkedWith(string $token): static
    {
        return $this->state(fn (): array => [
            'token_hash' => Secrets::hash($token),
            'linked_at' => now(),
            'device_name' => 'Tablet de prueba',
            'platform' => 'android',
            'app_version' => '0.1.0',
        ]);
    }

    public function revoked(): static
    {
        return $this->state(fn (): array => ['revoked_at' => now()]);
    }
}
