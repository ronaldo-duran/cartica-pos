<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\CashDirection;
use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Entrada o salida de efectivo con motivo (RF-006-03).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $shift_id
 * @property string|null $staff_member_id
 * @property CashDirection $direction
 * @property int $amount
 * @property string $reason
 * @property Carbon $occurred_at
 * @property-read StaffMember|null $staffMember
 */
class CashMovement extends Model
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
        'shift_id',
        'staff_member_id',
        'direction',
        'amount',
        'reason',
        'occurred_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'direction' => CashDirection::class,
            'amount' => 'integer',
            'occurred_at' => 'datetime',
        ];
    }

    /**
     * @return BelongsTo<StaffMember, $this>
     */
    public function staffMember(): BelongsTo
    {
        return $this->belongsTo(StaffMember::class);
    }
}
