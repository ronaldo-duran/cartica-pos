<?php

declare(strict_types=1);

namespace App\Actions\Merchants;

use App\Actions\Legal\RecordLegalAcceptance;
use App\Models\Merchant;
use App\Models\Station;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use SensitiveParameter;

/**
 * Crea el comercio y su dueno en una sola transaccion (RF-001-01).
 *
 * La cuenta queda activa cuando el dueno verifica el correo (RF-001-02): eso
 * lo hace el panel, que no deja entrar sin verificar.
 */
final readonly class CreateMerchantAccount
{
    public function __construct(private RecordLegalAcceptance $recordLegalAcceptance) {}

    public function handle(
        string $merchantName,
        string $ownerName,
        string $email,
        string $phone,
        #[SensitiveParameter] string $password,
        ?string $ipAddress,
    ): User {
        return DB::transaction(function () use ($merchantName, $ownerName, $email, $phone, $password, $ipAddress): User {
            $merchant = Merchant::query()->create([
                'name' => $merchantName,
                'phone' => $phone,
                'timezone' => 'America/Bogota',
            ]);

            $user = User::query()->create([
                'merchant_id' => $merchant->id,
                'name' => $ownerName,
                'email' => $email,
                'phone' => $phone,
                'password' => $password,
            ]);

            // La cuenta nace con una estacion para que las comandas tengan a
            // donde ir desde el primer producto (spec 002).
            Station::query()->create(['merchant_id' => $merchant->id, 'name' => 'Cocina']);

            $this->recordLegalAcceptance->handle($user, $ipAddress);

            return $user;
        });
    }
}
