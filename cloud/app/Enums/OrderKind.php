<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Tipo de pedido (RF-003-01).
 */
enum OrderKind: string
{
    case Table = 'table';
    case Counter = 'counter';
    case Takeout = 'takeout';
    case Delivery = 'delivery';

    public function label(): string
    {
        return match ($this) {
            self::Table => 'Mesa',
            self::Counter => 'Mostrador',
            self::Takeout => 'Para llevar',
            self::Delivery => 'Domicilio',
        };
    }
}
