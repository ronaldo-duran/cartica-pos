<?php

declare(strict_types=1);

namespace App\Actions\Registers;

use App\Models\Register;
use App\Models\RegisterLinkCode;

/**
 * Revoca una caja perdida o que ya no se usa (RF-001-12).
 *
 * El hash del token se conserva para poder decirle a esa caja que fue
 * revocada (CA-001-04) en vez de un 401 mudo. Los codigos pendientes se
 * anulan.
 */
final readonly class RevokeRegister
{
    public function handle(Register $register): void
    {
        RegisterLinkCode::query()
            ->where('register_id', $register->id)
            ->whereNull('used_at')
            ->delete();

        $register->revoked_at = now();
        $register->save();
    }
}
