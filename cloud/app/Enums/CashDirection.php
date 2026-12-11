<?php

declare(strict_types=1);

namespace App\Enums;

enum CashDirection: string
{
    case In = 'in';
    case Out = 'out';

    public function label(): string
    {
        return $this === self::In ? 'Entrada' : 'Salida';
    }
}
