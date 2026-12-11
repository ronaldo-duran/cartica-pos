<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Resources;

use App\Models\Merchant;
use App\Models\Register;
use App\Models\StaffMember;

/**
 * Lo que la caja necesita para trabajar sola (RF-001-09): su comercio, ella
 * misma y las personas con su PIN en hash para entrar sin red (RF-001-10).
 *
 * Van tambien las personas inactivas, marcadas, para que la caja las saque de
 * su copia local (RF-001-12).
 *
 * El formato esta en docs/contracts/api-v1.md y su ejemplo en
 * docs/contracts/examples/bootstrap.json.
 */
final class BootstrapPayload
{
    /**
     * @return array<string, mixed>
     */
    public static function for(Register $register): array
    {
        $merchant = Merchant::query()->findOrFail($register->merchant_id);

        return [
            'merchant' => [
                'id' => $merchant->id,
                'name' => $merchant->name,
                'timezone' => $merchant->timezone,
            ],
            'register' => [
                'id' => $register->id,
                'name' => $register->name,
                'prefix' => $register->prefix,
            ],
            'staff' => StaffMember::query()
                ->orderBy('name')
                ->get()
                ->map(fn (StaffMember $member): array => [
                    'id' => $member->id,
                    'name' => $member->name,
                    'role' => $member->role->value,
                    'pin_hash' => $member->pin_hash,
                    'is_active' => $member->is_active,
                ])
                ->all(),
            'server_time' => now()->toIso8601ZuluString(),
        ];
    }
}
