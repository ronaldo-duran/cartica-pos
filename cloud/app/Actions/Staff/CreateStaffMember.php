<?php

declare(strict_types=1);

namespace App\Actions\Staff;

use App\Enums\StaffRole;
use App\Models\StaffMember;
use SensitiveParameter;

/**
 * Crea una persona de caja en el comercio de la peticion (RF-001-05).
 */
final readonly class CreateStaffMember
{
    public function handle(string $name, StaffRole $role, #[SensitiveParameter] string $pin): StaffMember
    {
        PinGuard::assertValid($pin);

        $member = new StaffMember(['name' => $name, 'role' => $role, 'is_active' => true]);
        $member->pin_hash = PinGuard::hash($pin);
        $member->save();

        return $member;
    }
}
