<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Cuanto de un insumo usa una unidad vendida de un producto o de una opcion
 * de adicional (RF-016-02).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $supply_id
 * @property string|null $product_id
 * @property string|null $modifier_option_id
 * @property int $quantity
 * @property-read Supply $supply
 */
class RecipeLine extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'supply_id',
        'product_id',
        'modifier_option_id',
        'quantity',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return ['quantity' => 'integer'];
    }

    /**
     * @return BelongsTo<Supply, $this>
     */
    public function supply(): BelongsTo
    {
        return $this->belongsTo(Supply::class);
    }

    /**
     * @return BelongsTo<Product, $this>
     */
    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class);
    }
}
