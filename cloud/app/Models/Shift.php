<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Turno de una caja (spec 006). Lo crean y cierran los eventos
 * `shift.opened` y `shift.closed`.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $register_id
 * @property string|null $opened_by
 * @property Carbon $opened_at
 * @property int $opening_cash
 * @property string|null $closed_by
 * @property Carbon|null $closed_at
 * @property array<string, int>|null $counted
 * @property-read Register $register
 * @property-read StaffMember|null $opener
 * @property-read StaffMember|null $closer
 * @property-read \Illuminate\Database\Eloquent\Collection<int, CashMovement> $cashMovements
 */
class Shift extends Model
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
        'opened_by',
        'opened_at',
        'opening_cash',
        'closed_by',
        'closed_at',
        'counted',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'opened_at' => 'datetime',
            'closed_at' => 'datetime',
            'opening_cash' => 'integer',
            'counted' => 'array',
        ];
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
    public function opener(): BelongsTo
    {
        return $this->belongsTo(StaffMember::class, 'opened_by');
    }

    /**
     * @return BelongsTo<StaffMember, $this>
     */
    public function closer(): BelongsTo
    {
        return $this->belongsTo(StaffMember::class, 'closed_by');
    }

    /**
     * @return HasMany<CashMovement, $this>
     */
    public function cashMovements(): HasMany
    {
        return $this->hasMany(CashMovement::class);
    }
}
