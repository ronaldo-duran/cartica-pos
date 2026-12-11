<?php

declare(strict_types=1);

namespace App\Actions\Registers;

use App\Enums\RegisterPlatform;
use App\Models\Register;
use App\Models\RegisterLinkCode;
use App\Models\Scopes\MerchantScope;
use App\Support\Registers\Secrets;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use SensitiveParameter;

/**
 * Cambia un codigo de vinculacion por el token de la caja (RF-001-09,
 * CA-001-02).
 *
 * Se busca sin el scope por comercio porque aun no hay comercio: el codigo es
 * lo que lo dice. Un codigo usado, vencido o inexistente da el mismo error,
 * para no revelar cual de las tres cosas paso.
 *
 * Vincular otra vez una caja (revocada o no) le da un token nuevo y deja sin
 * efecto el anterior.
 */
final readonly class LinkRegister
{
    /**
     * @return array{0: Register, 1: string}
     *
     * @throws ValidationException
     */
    public function handle(
        #[SensitiveParameter] string $code,
        string $deviceName,
        RegisterPlatform $platform,
        string $appVersion,
    ): array {
        $hash = Secrets::hash(Secrets::normalizeCode($code));

        return DB::transaction(function () use ($hash, $deviceName, $platform, $appVersion): array {
            $linkCode = RegisterLinkCode::query()
                ->withoutGlobalScope(MerchantScope::class)
                ->where('code_hash', $hash)
                ->lockForUpdate()
                ->first();

            if ($linkCode === null || $linkCode->used_at !== null || $linkCode->expires_at->isPast()) {
                throw ValidationException::withMessages([
                    'code' => 'El codigo no es valido o ya vencio. Genera uno nuevo en el panel.',
                ]);
            }

            $register = Register::query()
                ->withoutGlobalScope(MerchantScope::class)
                ->whereKey($linkCode->register_id)
                ->firstOrFail();

            $token = Secrets::newToken();

            $linkCode->used_at = now();
            $linkCode->save();

            $register->token_hash = Secrets::hash($token);
            $register->device_name = $deviceName;
            $register->platform = $platform;
            $register->app_version = $appVersion;
            $register->linked_at = now();
            $register->revoked_at = null;
            $register->last_seen_at = now();
            $register->save();

            return [$register, $token];
        });
    }
}
