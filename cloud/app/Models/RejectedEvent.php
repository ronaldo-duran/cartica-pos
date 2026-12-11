<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Evento que la nube no acepto y que la caja dejo en cuarentena
 * (RF-004-06). El panel lo muestra para revisarlo.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $register_id
 * @property string $event_id
 * @property string|null $type
 * @property string $error
 * @property array<array-key, mixed> $raw
 * @property Carbon $created_at
 * @property-read Register $register
 */
class RejectedEvent extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'register_id',
        'event_id',
        'type',
        'error',
        'raw',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'raw' => 'array',
        ];
    }

    /**
     * @return BelongsTo<Register, $this>
     */
    public function register(): BelongsTo
    {
        return $this->belongsTo(Register::class);
    }
}
