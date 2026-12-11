<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;

/**
 * Elemento fijo del plano: pared, barra, puerta (spec 017).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $dining_area_id
 * @property string $kind
 * @property string|null $label
 * @property int $x
 * @property int $y
 * @property int $width
 * @property int $height
 */
class FloorElement extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    public const array KINDS = ['wall', 'bar', 'door', 'kitchen', 'restroom', 'plant'];

    /**
     * @var list<string>
     */
    protected $fillable = ['merchant_id', 'dining_area_id', 'kind', 'label', 'x', 'y', 'width', 'height'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return ['x' => 'integer', 'y' => 'integer', 'width' => 'integer', 'height' => 'integer'];
    }
}
