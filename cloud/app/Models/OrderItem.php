<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;

/**
 * Item del pedido con nombre y precio del momento (spec 003).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $order_id
 * @property int $batch
 * @property string $product_id
 * @property string $name
 * @property int $unit_price
 * @property int $quantity
 * @property list<array{option_id: string, name: string, price: int}> $modifiers
 * @property int $line_total
 * @property string|null $note
 * @property string|null $station_id
 * @property Carbon|null $sent_at
 * @property Carbon|null $removed_at
 * @property string|null $removed_reason
 * @property string|null $removed_by
 */
class OrderItem extends Model
{
    use BelongsToMerchant;

    public $incrementing = false;

    public $timestamps = false;

    protected $keyType = 'string';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'id',
        'merchant_id',
        'order_id',
        'batch',
        'product_id',
        'name',
        'unit_price',
        'quantity',
        'modifiers',
        'line_total',
        'note',
        'station_id',
        'sent_at',
        'removed_at',
        'removed_reason',
        'removed_by',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'batch' => 'integer',
            'unit_price' => 'integer',
            'quantity' => 'integer',
            'line_total' => 'integer',
            'modifiers' => 'array',
            'sent_at' => 'datetime',
            'removed_at' => 'datetime',
        ];
    }
}
