<?php

declare(strict_types=1);

namespace App\Actions\Registers;

use App\Models\Register;
use App\Models\RegisterLinkCode;
use App\Support\Registers\Secrets;
use Illuminate\Support\Facades\DB;

/**
 * Genera el codigo de vinculacion de una caja (RF-001-08): 8 caracteres,
 * vence a los 15 minutos y sirve una vez. Un codigo nuevo anula los
 * anteriores sin usar de la misma caja.
 *
 * Devuelve el codigo en claro: es la unica vez que existe asi.
 */
final readonly class GenerateLinkCode
{
    public function handle(Register $register): string
    {
        $code = Secrets::newLinkCode();

        DB::transaction(function () use ($register, $code): void {
            RegisterLinkCode::query()
                ->where('register_id', $register->id)
                ->whereNull('used_at')
                ->delete();

            RegisterLinkCode::query()->create([
                'merchant_id' => $register->merchant_id,
                'register_id' => $register->id,
                'code_hash' => Secrets::hash($code),
                'expires_at' => now()->addMinutes(config()->integer('pos.link_code_ttl_minutes')),
            ]);
        });

        return $code;
    }
}
