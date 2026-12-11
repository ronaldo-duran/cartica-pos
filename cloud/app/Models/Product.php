<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use App\Models\Concerns\BumpsMenuVersion;
use Database\Factories\ProductFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Support\Carbon;

/**
 * Producto de la carta (RF-002-02). Precio en pesos enteros.
 *
 * El agotado lo cambian el panel o las cajas; gana el cambio mas reciente
 * segun `sold_out_changed_at` (RF-002-09).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $category_id
 * @property string|null $station_id
 * @property string $name
 * @property string|null $description
 * @property int $price
 * @property int $position
 * @property bool $is_active
 * @property bool $is_sold_out
 * @property Carbon|null $sold_out_changed_at
 * @property-read Category $category
 * @property-read \Illuminate\Database\Eloquent\Collection<int, ModifierGroup> $modifierGroups
 */
class Product extends Model
{
    use BelongsToMerchant;
    use BumpsMenuVersion;

    /** @use HasFactory<ProductFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'category_id',
        'station_id',
        'name',
        'description',
        'price',
        'position',
        'is_active',
        'is_sold_out',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'price' => 'integer',
            'position' => 'integer',
            'is_active' => 'boolean',
            'is_sold_out' => 'boolean',
            'sold_out_changed_at' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        // Un cambio de agotado desde el panel tambien lleva su hora, para
        // compararlo con los que llegan de las cajas.
        static::saving(static function (Product $product): void {
            if ($product->isDirty('is_sold_out') && ! $product->isDirty('sold_out_changed_at')) {
                $product->sold_out_changed_at = Carbon::now();
            }
        });
    }

    /**
     * @return BelongsTo<Category, $this>
     */
    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    /**
     * @return BelongsTo<Station, $this>
     */
    public function station(): BelongsTo
    {
        return $this->belongsTo(Station::class);
    }

    /**
     * @return BelongsToMany<ModifierGroup, $this, ProductModifierGroup>
     */
    public function modifierGroups(): BelongsToMany
    {
        return $this->belongsToMany(ModifierGroup::class, 'product_modifier_group')
            ->using(ProductModifierGroup::class)
            ->withPivot('position')
            ->orderByPivot('position');
    }
}
