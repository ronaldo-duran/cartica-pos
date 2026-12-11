<?php

declare(strict_types=1);

namespace App\Models;

use App\Support\Menu\MenuVersion;
use Illuminate\Database\Eloquent\Relations\Pivot;

/**
 * Asignacion de un grupo de adicionales a un producto. Asignar o quitar
 * tambien cambia la carta (RF-002-05).
 *
 * @property string $product_id
 * @property string $modifier_group_id
 * @property int $position
 */
class ProductModifierGroup extends Pivot
{
    protected $table = 'product_modifier_group';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'product_id',
        'modifier_group_id',
        'position',
    ];

    protected static function booted(): void
    {
        $bump = static function (ProductModifierGroup $pivot): void {
            MenuVersion::bump(Product::query()->withoutGlobalScopes()->whereKey($pivot->product_id)->value('merchant_id'));
        };

        static::saved($bump);
        static::deleted($bump);
    }
}
