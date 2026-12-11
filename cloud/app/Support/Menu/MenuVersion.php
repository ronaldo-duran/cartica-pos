<?php

declare(strict_types=1);

namespace App\Support\Menu;

use App\Models\Merchant;
use App\Support\Cartica\CarticaPublisher;

/**
 * Numero de version de la carta de un comercio (RF-002-05).
 *
 * Se incrementa en la base, no en PHP, para que dos cambios a la vez no se
 * pisen.
 */
final class MenuVersion
{
    public static function bump(mixed $merchantId): void
    {
        if (! is_string($merchantId)) {
            return;
        }

        Merchant::query()->whereKey($merchantId)->increment('menu_version');

        // Si esta conectado con Cartica, la carta sale para alla (spec 008).
        CarticaPublisher::menuChanged($merchantId);
    }

    public static function current(string $merchantId): int
    {
        $version = Merchant::query()->whereKey($merchantId)->value('menu_version');

        return is_numeric($version) ? (int) $version : 0;
    }
}
