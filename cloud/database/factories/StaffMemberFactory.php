<?php

declare(strict_types=1);

namespace Database\Factories;

use App\Actions\Staff\PinGuard;
use App\Enums\StaffRole;
use App\Models\Merchant;
use App\Models\StaffMember;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<StaffMember>
 */
class StaffMemberFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'merchant_id' => Merchant::factory(),
            'name' => fake()->firstName(),
            'role' => StaffRole::Cashier,
            'pin_hash' => PinGuard::hash('1234'),
            'is_active' => true,
        ];
    }

    public function pin(string $pin): static
    {
        return $this->state(fn (): array => ['pin_hash' => PinGuard::hash($pin)]);
    }

    public function role(StaffRole $role): static
    {
        return $this->state(fn (): array => ['role' => $role]);
    }

    public function inactive(): static
    {
        return $this->state(fn (): array => ['is_active' => false]);
    }
}
