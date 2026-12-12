<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\StockMovementKind;
use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;
use LogicException;

/**
 * Cambio de existencia de un insumo. No se edita ni se borra: un error se
 * corrige con otro movimiento (RF-016-05).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $supply_id
 * @property StockMovementKind $kind
 * @property int $quantity
 * @property string|null $order_id
 * @property string|null $supplier
 * @property string|null $note
 * @property string|null $user_id
 * @property Carbon $occurred_at
 * @property Carbon|null $created_at
 * @property-read Supply $supply
 * @property-read Order|null $order
 * @property-read User|null $user
 */
class StockMovement extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    public const UPDATED_AT = null;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'supply_id',
        'kind',
        'quantity',
        'order_id',
        'supplier',
        'note',
        'user_id',
        'occurred_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'kind' => StockMovementKind::class,
            'quantity' => 'integer',
            'occurred_at' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::updating(static function (): never {
            throw new LogicException('Un movimiento de inventario no se edita.');
        });
        static::deleting(static function (): never {
            throw new LogicException('Un movimiento de inventario no se borra.');
        });
    }

    /**
     * @return BelongsTo<Supply, $this>
     */
    public function supply(): BelongsTo
    {
        return $this->belongsTo(Supply::class);
    }

    /**
     * @return BelongsTo<Order, $this>
     */
    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
