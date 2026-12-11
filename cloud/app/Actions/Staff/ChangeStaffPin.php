<?php

declare(strict_types=1);

namespace App\Actions\Staff;

use App\Models\StaffMember;
use SensitiveParameter;

/**
 * El dueno cambia el PIN de una persona (RF-001-06). El PIN viejo no se
 * muestra nunca.
 */
final readonly class ChangeStaffPin
{
    public function handle(StaffMember $member, #[SensitiveParameter] string $pin): void
    {
        PinGuard::assertValid($pin, $member->id);

        $member->pin_hash = PinGuard::hash($pin);
        $member->save();
    }
}
