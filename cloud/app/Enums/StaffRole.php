<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Rol de una persona en la caja (RF-001-05).
 *
 * En la base se guarda como texto. El dueno puede hacer todo; el cajero vende
 * y cobra; cocina solo ve las comandas.
 */
enum StaffRole: string
{
    case Owner = 'owner';
    case Cashier = 'cashier';
    case Kitchen = 'kitchen';

    public function label(): string
    {
        return match ($this) {
            self::Owner => 'Dueno',
            self::Cashier => 'Cajero',
            self::Kitchen => 'Cocina',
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
