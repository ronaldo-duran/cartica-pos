<?php

declare(strict_types=1);

namespace App\Actions\Staff;

use App\Models\StaffMember;
use Illuminate\Validation\ValidationException;
use SensitiveParameter;

/**
 * Reglas del PIN (RF-001-05, RF-001-06): de 4 a 6 digitos y unico entre las
 * personas activas del comercio.
 *
 * Como solo se guarda el hash, la unicidad se comprueba contra cada hash. Un
 * comercio tiene pocas personas, asi que el costo es bajo.
 *
 * El hash es bcrypt de costo 10: la caja lo verifica sin red (plan 001,
 * seccion 4).
 */
final class PinGuard
{
    public const int BCRYPT_COST = 10;

    public static function hash(#[SensitiveParameter] string $pin): string
    {
        return password_hash($pin, PASSWORD_BCRYPT, ['cost' => self::BCRYPT_COST]);
    }

    /**
     * @throws ValidationException
     */
    public static function assertValid(#[SensitiveParameter] string $pin, ?string $ignoreId = null, string $field = 'pin'): void
    {
        if (preg_match('/^\d{4,6}$/', $pin) !== 1) {
            throw ValidationException::withMessages([$field => 'El PIN debe tener de 4 a 6 digitos.']);
        }

        $taken = StaffMember::query()
            ->where('is_active', true)
            ->when($ignoreId !== null, fn ($query) => $query->whereKeyNot($ignoreId))
            ->get(['id', 'pin_hash'])
            ->contains(fn (StaffMember $member): bool => password_verify($pin, $member->pin_hash));

        if ($taken) {
            throw ValidationException::withMessages([$field => 'Ese PIN ya lo usa otra persona del comercio.']);
        }
    }
}
