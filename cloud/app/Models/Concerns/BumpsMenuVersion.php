<?php

declare(strict_types=1);

namespace App\Models\Concerns;

use App\Support\Menu\MenuVersion;
use Illuminate\Database\Eloquent\Model;

/**
 * Todo cambio de la carta sube su version (RF-002-05). Asi la caja sabe que
 * tiene que descargarla otra vez.
 *
 * @mixin Model
 */
trait BumpsMenuVersion
{
    public static function bootBumpsMenuVersion(): void
    {
        $bump = static function (Model $model): void {
            MenuVersion::bump($model->getAttribute('merchant_id'));
        };

        static::saved($bump);
        static::deleted($bump);
    }
}
