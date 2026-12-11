<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Salon del plano del restaurante (spec 017). Se guarda entero con
 * `FloorLayout::save`, que sube la version de la carta una sola vez.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $name
 * @property int $position
 * @property int $width
 * @property int $height
 * @property-read \Illuminate\Database\Eloquent\Collection<int, DiningTable> $tables
 * @property-read \Illuminate\Database\Eloquent\Collection<int, FloorElement> $elements
 */
class DiningArea extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = ['merchant_id', 'name', 'position', 'width', 'height'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return ['position' => 'integer', 'width' => 'integer', 'height' => 'integer'];
    }

    /**
     * @return HasMany<DiningTable, $this>
     */
    public function tables(): HasMany
    {
        return $this->hasMany(DiningTable::class);
    }

    /**
     * @return HasMany<FloorElement, $this>
     */
    public function elements(): HasMany
    {
        return $this->hasMany(FloorElement::class);
    }
}
