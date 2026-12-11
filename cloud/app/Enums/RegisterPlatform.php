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
}
