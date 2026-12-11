<?php

declare(strict_types=1);

namespace App\Support\Tenancy;

use App\Models\Merchant;
use App\Models\Register;
use App\Models\User;
use Illuminate\Support\Facades\Auth;

/**
 * El comercio de la peticion en curso (RNF-001-01).
 *
 * Hay dos formas de saberlo:
 *
 * - La API de la caja lo fija de forma explicita con `actAsRegister()` en el
 *   middleware que valida el token.
 * - El panel lo deduce del dueno con sesion web.
 *
 * Sin ninguna de las dos (consola, colas, semillas) no hay comercio y el
 * scope no filtra: esos procesos no los dispara un visitante. Toda ruta que
 * atiende a un comercio pasa por uno de los dos caminos de arriba, y las
 * pruebas de seguridad lo comprueban.
 *
 * Vive como `scoped` en el contenedor: se reinicia en cada peticion.
 */
final class Tenant
{
    private ?string $merchantId = null;

    private ?Register $register = null;

    public function actAsRegister(Register $register): void
    {
        $this->register = $register;
        $this->merchantId = $register->merchant_id;
    }

    public function actAsMerchant(string $merchantId): void
    {
        $this->merchantId = $merchantId;
    }

    public function merchantId(): ?string
    {
        if ($this->merchantId !== null) {
            return $this->merchantId;
        }

        $user = Auth::guard('web')->user();

        return $user instanceof User ? $user->merchant_id : null;
    }

    /**
     * Zona horaria en la que el comercio ve las horas. En la base todo va en
     * UTC.
     */
    public function timezone(): string
    {
        $merchantId = $this->merchantId();

        $timezone = $merchantId === null ? null : Merchant::query()->whereKey($merchantId)->value('timezone');

        return is_string($timezone) ? $timezone : config()->string('pos.default_timezone');
    }

    public function register(): ?Register
    {
        return $this->register;
    }

    public function forget(): void
    {
        $this->merchantId = null;
        $this->register = null;
    }
}
