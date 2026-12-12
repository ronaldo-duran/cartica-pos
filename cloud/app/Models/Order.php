<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\OrderKind;
use App\Enums\OrderStatus;
use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Pedido (spec 003), armado desde sus eventos. Nada se borra: anular es un
 * estado con motivo.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $register_id
 * @property string|null $shift_id
 * @property string $number
 * @property int $sequence
 * @property OrderKind $kind
 * @property string|null $table_label
 * @property string|null $customer_name
 * @property string|null $customer_phone
 * @property string|null $customer_address
 * @property int $delivery_fee
 * @property int $discount
 * @property string|null $discount_reason
 * @property OrderStatus $status
 * @property int|null $total
 * @property Carbon|null $bill_requested_at
 * @property string|null $created_by
 * @property Carbon $created_at
 * @property Carbon|null $paid_at
 * @property Carbon|null $voided_at
 * @property Carbon|null $stock_applied_at
 * @property Carbon|null $stock_reversed_at
 * @property string|null $void_reason
 * @property-read Register $register
 * @property-read StaffMember|null $creator
 * @property-read \Illuminate\Database\Eloquent\Collection<int, OrderItem> $items
 * @property-read \Illuminate\Database\Eloquent\Collection<int, Payment> $payments
 */
class Order extends Model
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
        'register_id',
        'shift_id',
        'number',
        'sequence',
        'kind',
        'table_label',
        'customer_name',
        'customer_phone',
        'customer_address',
        'delivery_fee',
        'discount',
        'discount_reason',
        'status',
        'total',
        'bill_requested_at',
        'created_by',
        'created_at',
        'paid_at',
        'voided_at',
        'void_reason',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'kind' => OrderKind::class,
            'status' => OrderStatus::class,
            'sequence' => 'integer',
            'delivery_fee' => 'integer',
            'discount' => 'integer',
            'total' => 'integer',
            'created_at' => 'datetime',
            'bill_requested_at' => 'datetime',
            'paid_at' => 'datetime',
            'voided_at' => 'datetime',
            'stock_applied_at' => 'datetime',
            'stock_reversed_at' => 'datetime',
        ];
    }

    /**
     * Suma de los items que siguen en el pedido.
     */
    public function subtotal(): int
    {
        return (int) $this->items()->whereNull('removed_at')->sum('line_total');
    }

    /**
     * Como se nombra: "Mesa 4", "Domicilio Ana" o el numero.
     */
    public function title(): string
    {
        return match ($this->kind) {
            OrderKind::Table => 'Mesa '.$this->table_label,
            OrderKind::Delivery => 'Domicilio '.$this->customer_name,
            default => $this->kind->label(),
        };
    }

    /**
     * @return BelongsTo<Register, $this>
     */
    public function register(): BelongsTo
    {
        return $this->belongsTo(Register::class);
    }

    /**
     * @return BelongsTo<StaffMember, $this>
     */
    public function creator(): BelongsTo
    {
        return $this->belongsTo(StaffMember::class, 'created_by');
    }

    /**
     * @return HasMany<OrderItem, $this>
     */
    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    /**
     * @return HasMany<Payment, $this>
     */
    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }
}
