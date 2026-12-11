<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Por que cambio la existencia de un insumo (RF-016-04, RF-016-05).
 */
enum StockMovementKind: string
{
    case Sale = 'sale';
    case SaleReversal = 'sale_reversal';
    case Purchase = 'purchase';
    case Waste = 'waste';
    case Count = 'count';

    public function label(): string
    {
        return match ($this) {
            self::Sale => 'Venta',
            self::SaleReversal => 'Venta anulada',
            self::Purchase => 'Compra',
            self::Waste => 'Merma',
            self::Count => 'Ajuste por conteo',
        };
    }

    /**
     * @return array<string, string>
     */
    public static function options(): array
    {
        $options = [];

        foreach (self::cases() as $case) {
            $options[$case->value] = $case->label();
        }

        return $options;
    }
}
