<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\SupplyUnit;
use App\Models\Concerns\BelongsToMerchant;
use App\Support\Inventory\Inventory;
use Database\Factories\SupplyFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Insumo del inventario (RF-016-01). La existencia no se guarda: es la suma
 * de sus movimientos (RF-016-05).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $name
 * @property SupplyUnit $unit
 * @property int $min_stock
 * @property bool $blocks_products
 * @property bool $is_active
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property int|string|null $movements_sum_quantity
 */
class Supply extends Model
{
    use BelongsToMerchant;

    /** @use HasFactory<SupplyFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'name',
        'unit',
        'min_stock',
        'blocks_products',
        'is_active',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'unit' => SupplyUnit::class,
            'min_stock' => 'integer',
            'blocks_products' => 'boolean',
            'is_active' => 'boolean',
        ];
    }

    protected static function booted(): void
    {
        // Si deja de agotar productos (o se desactiva), los que agoto vuelven.
        static::updated(static function (Supply $supply): void {
            if ($supply->wasChanged(['blocks_products', 'is_active'])) {
                app(Inventory::class)->refreshAvailability($supply->merchant_id, [$supply->id]);
            }
        });
    }

    /**
     * @return HasMany<StockMovement, $this>
     */
    public function movements(): HasMany
    {
        return $this->hasMany(StockMovement::class);
    }

    /**
     * @return HasMany<RecipeLine, $this>
     */
    public function recipeLines(): HasMany
    {
        return $this->hasMany(RecipeLine::class);
    }

    /**
     * Existencia actual: la suma cargada con `withSum` o, si no, la de la
     * base.
     */
    public function stock(): int
    {
        if ($this->movements_sum_quantity !== null) {
            return (int) $this->movements_sum_quantity;
        }

        return (int) StockMovement::query()
            ->withoutGlobalScopes()
            ->where('supply_id', $this->id)
            ->sum('quantity');
    }

    public function isLow(): bool
    {
        return $this->stock() < $this->min_stock || $this->stock() <= 0;
    }

    public function format(int $quantity): string
    {
        return number_format($quantity, 0, ',', '.').' '.$this->unit->short();
    }
}
