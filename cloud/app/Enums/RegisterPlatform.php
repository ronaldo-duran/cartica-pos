<?php

declare(strict_types=1);

namespace App\Enums;

/**
 * Sistema operativo de una caja vinculada.
 */
enum RegisterPlatform: string
{
    case Android = 'android';
    case Windows = 'windows';

    public function label(): string
    {
        return match ($this) {
            self::Android => 'Android',
            self::Windows => 'Windows',
        };
    }

    /**
     * Extension del archivo que se instala (RF-009-01).
     */
    public function extension(): string
    {
        return match ($this) {
            self::Android => 'apk',
            self::Windows => 'exe',
        };
    }
}
