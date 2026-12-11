<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\PaymentMethod;
use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Pago de un pedido. El efectivo va sin vueltas (RF-006-07).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $order_id
 * @property string $shift_id
 * @property PaymentMethod $method
 * @property int $amount
 * @property Carbon $paid_at
 */
class Payment extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    public $timestamps = false;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'order_id',
        'shift_id',
        'method',
        'amount',
        'paid_at',
    ];

    /**
     * @return BelongsTo<Order, $this>
     */
    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'method' => PaymentMethod::class,
            'amount' => 'integer',
            'paid_at' => 'datetime',
        ];
    }
}
