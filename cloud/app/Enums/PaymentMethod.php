<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Medios de pago de la fase 1 (RF-003-07). El datafono es externo.
 */
enum PaymentMethod: string
{
    case Cash = 'cash';
    case Transfer = 'transfer';
    case Card = 'card';

    public function label(): string
    {
        return match ($this) {
            self::Cash => 'Efectivo',
            self::Transfer => 'Transferencia',
            self::Card => 'Datafono',
        };
    }
}
