<?php

declare(strict_types=1);

namespace App\Enums;

enum OrderStatus: string
{
    case Open = 'open';
    case Paid = 'paid';
    case Voided = 'voided';

    public function label(): string
    {
        return match ($this) {
            self::Open => 'Abierto',
            self::Paid => 'Cobrado',
            self::Voided => 'Anulado',
        };
    }

    public function color(): string
    {
        return match ($this) {
            self::Open => 'warning',
            self::Paid => 'success',
            self::Voided => 'danger',
        };
    }
}
