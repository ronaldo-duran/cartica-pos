<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use App\Models\Concerns\BumpsMenuVersion;
use App\Support\Cartica\CarticaPublisher;
use App\Support\Photos\PhotoStore;
use Database\Factories\ProductFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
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
 * @property bool $sold_out_by_stock
 * @property string|null $photo_path
 * @property-read Category $category
 * @property-read \Illuminate\Database\Eloquent\Collection<int, ModifierGroup> $modifierGroups
 * @property-read \Illuminate\Database\Eloquent\Collection<int, RecipeLine> $recipeLines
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
        'sold_out_by_stock',
        'photo_path',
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
            'sold_out_by_stock' => 'boolean',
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

            // Un agotado puesto a mano no lo levanta el inventario
            // (RF-016-06).
            if ($product->isDirty('is_sold_out') && ! $product->isDirty('sold_out_by_stock')) {
                $product->sold_out_by_stock = false;
            }
        });

        // El agotado sale al instante hacia Cartica, venga de la caja o del
        // panel (RF-008-04).
        static::saved(static function (Product $product): void {
            if ($product->wasChanged('is_sold_out')) {
                CarticaPublisher::availabilityChanged($product);
            }
        });

        // La foto vieja no se queda ocupando disco.
        static::updated(static function (Product $product): void {
            if ($product->wasChanged('photo_path')) {
                $old = $product->getOriginal('photo_path');
                PhotoStore::delete(is_string($old) ? $old : null);
            }
        });
        static::deleted(static function (Product $product): void {
            PhotoStore::delete($product->photo_path);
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

    /**
     * Receta para el inventario (RF-016-02).
     *
     * @return HasMany<RecipeLine, $this>
     */
    public function recipeLines(): HasMany
    {
        return $this->hasMany(RecipeLine::class);
    }
}
