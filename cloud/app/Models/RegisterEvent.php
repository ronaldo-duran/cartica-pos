<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;
use LogicException;

/**
 * Hecho que subio una caja (spec 004, ADR 0002). Inmutable: si algo cambia,
 * la caja manda otro evento.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $register_id
 * @property string|null $staff_member_id
 * @property string $type
 * @property int $schema_version
 * @property Carbon $occurred_at
 * @property Carbon $received_at
 * @property int $clock_skew_seconds
 * @property bool $needs_review
 * @property array<string, mixed> $payload
 * @property-read Register $register
 * @property-read StaffMember|null $staffMember
 */
class RegisterEvent extends Model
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
        'staff_member_id',
        'type',
        'schema_version',
        'occurred_at',
        'received_at',
        'clock_skew_seconds',
        'needs_review',
        'payload',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'schema_version' => 'integer',
            'occurred_at' => 'datetime',
            'received_at' => 'datetime',
            'clock_skew_seconds' => 'integer',
            'needs_review' => 'boolean',
            'payload' => 'array',
        ];
    }

    protected static function booted(): void
    {
        static::updating(static function (): never {
            throw new LogicException('Los eventos no se editan (ADR 0002).');
        });
        static::deleting(static function (): never {
            throw new LogicException('Los eventos no se borran (ADR 0002).');
        });
    }

    /**
     * Valor entero del payload ya validado por su manejador.
     */
    public function int(string $key): int
    {
        $value = $this->payload[$key] ?? null;

        return is_int($value) ? $value : (is_numeric($value) ? (int) $value : 0);
    }

    /**
     * Texto opcional del payload ya validado por su manejador.
     */
    public function text(string $key): ?string
    {
        $value = $this->payload[$key] ?? null;

        return is_string($value) ? $value : null;
    }

    /**
     * Hora del hecho corregida con el desfase del reloj de la caja.
     */
    public function correctedOccurredAt(): Carbon
    {
        return $this->occurred_at->copy()->subSeconds($this->clock_skew_seconds);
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
    public function staffMember(): BelongsTo
    {
        return $this->belongsTo(StaffMember::class);
    }
}
