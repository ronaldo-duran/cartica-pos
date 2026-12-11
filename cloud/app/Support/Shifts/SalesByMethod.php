<?php

declare(strict_types=1);

namespace App\Support\Shifts;

use App\Models\Shift;

/**
 * Ventas cobradas del turno por medio de pago. La spec 003 lo llena con los
 * pagos de los pedidos.
 */
final class SalesByMethod
{
    /**
     * @return array<string, int>
     */
    public static function for(Shift $shift): array
    {
        return [];
    }
}
