<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use App\Models\Concerns\BumpsMenuVersion;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Opcion de un grupo de adicionales, con precio cero o mayor (RF-002-03).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $modifier_group_id
 * @property string $name
 * @property int $price
 * @property int $position
 * @property bool $is_active
 * @property-read \Illuminate\Database\Eloquent\Collection<int, RecipeLine> $recipeLines
 */
class ModifierOption extends Model
{
    use BelongsToMerchant;
    use BumpsMenuVersion;
    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'modifier_group_id',
        'name',
        'price',
        'position',
        'is_active',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return ['price' => 'integer', 'position' => 'integer', 'is_active' => 'boolean'];
    }

    /**
     * @return BelongsTo<ModifierGroup, $this>
     */
    public function group(): BelongsTo
    {
        return $this->belongsTo(ModifierGroup::class, 'modifier_group_id');
    }

    /**
     * Receta del adicional (RF-016-02).
     *
     * @return HasMany<RecipeLine, $this>
     */
    public function recipeLines(): HasMany
    {
        return $this->hasMany(RecipeLine::class);
    }
}
