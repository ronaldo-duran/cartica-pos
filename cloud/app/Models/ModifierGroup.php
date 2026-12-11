<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use App\Models\Concerns\BumpsMenuVersion;
use Database\Factories\ModifierGroupFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Grupo de adicionales con minimo y maximo de opciones (RF-002-03). Se
 * comparte entre productos.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $name
 * @property int $min_choices
 * @property int $max_choices
 * @property-read \Illuminate\Database\Eloquent\Collection<int, ModifierOption> $options
 */
class ModifierGroup extends Model
{
    use BelongsToMerchant;
    use BumpsMenuVersion;

    /** @use HasFactory<ModifierGroupFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'name',
        'min_choices',
        'max_choices',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return ['min_choices' => 'integer', 'max_choices' => 'integer'];
    }

    /**
     * @return HasMany<ModifierOption, $this>
     */
    public function options(): HasMany
    {
        return $this->hasMany(ModifierOption::class)->orderBy('position');
    }

    /**
     * @return BelongsToMany<Product, $this, ProductModifierGroup>
     */
    public function products(): BelongsToMany
    {
        return $this->belongsToMany(Product::class, 'product_modifier_group')->using(ProductModifierGroup::class);
    }
}
