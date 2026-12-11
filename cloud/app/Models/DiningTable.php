<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

/**
 * Mesa del plano (spec 017). El pedido de mesa la nombra por `name`
 * (spec 003), que es unico en el comercio.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $dining_area_id
 * @property string $name
 * @property int $seats
 * @property string $shape
 * @property int $x
 * @property int $y
 * @property int $width
 * @property int $height
 * @property bool $is_active
 */
class DiningTable extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    public const array SHAPES = ['square', 'round', 'rect'];

    /**
     * @var list<string>
     */
    protected $fillable = ['merchant_id', 'dining_area_id', 'name', 'seats', 'shape', 'x', 'y', 'width', 'height', 'is_active'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'seats' => 'integer',
            'x' => 'integer',
            'y' => 'integer',
            'width' => 'integer',
            'height' => 'integer',
            'is_active' => 'boolean',
        ];
    }
}
