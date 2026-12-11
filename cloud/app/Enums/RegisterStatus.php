<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Estado de una caja, derivado de sus fechas (no se guarda).
 */
enum RegisterStatus: string
{
    case Pending = 'pending';
    case Linked = 'linked';
    case Revoked = 'revoked';

    public function label(): string
    {
        return match ($this) {
            self::Pending => 'Sin vincular',
            self::Linked => 'Vinculada',
            self::Revoked => 'Revocada',
        };
    }

    public function color(): string
    {
        return match ($this) {
            self::Pending => 'gray',
            self::Linked => 'success',
            self::Revoked => 'danger',
        };
    }
}
