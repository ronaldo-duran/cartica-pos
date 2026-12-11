<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Unidad de un insumo (RF-016-01). Las cantidades son enteros de esta
 * unidad (RNF-016-01).
 */
enum SupplyUnit: string
{
    case Unit = 'unit';
    case Gram = 'g';
    case Milliliter = 'ml';

    public function label(): string
    {
        return match ($this) {
            self::Unit => 'Unidades',
            self::Gram => 'Gramos',
            self::Milliliter => 'Mililitros',
        };
    }

    public function short(): string
    {
        return match ($this) {
            self::Unit => 'und',
            self::Gram => 'g',
            self::Milliliter => 'ml',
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
