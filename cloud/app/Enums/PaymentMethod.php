<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Medios de pago (RF-003-07, RF-014-01). El datafono es externo; Bre-B se
 * confirma por SMS o a mano.
 */
enum PaymentMethod: string
{
    case Cash = 'cash';
    case Transfer = 'transfer';
    case Card = 'card';
    case Breb = 'breb';

    public function label(): string
    {
        return match ($this) {
            self::Cash => 'Efectivo',
            self::Transfer => 'Transferencia',
            self::Card => 'Datafono',
            self::Breb => 'Bre-B',
        };
    }
}
