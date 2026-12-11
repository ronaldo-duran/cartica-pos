<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\RegisterPlatform;
use App\Enums\RegisterStatus;
use App\Models\Concerns\BelongsToMerchant;
use Database\Factories\RegisterFactory;
use Illuminate\Database\Eloquent\Attributes\Scope;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use OwenIt\Auditing\Auditable;
use OwenIt\Auditing\Contracts\Auditable as AuditableContract;

/**
 * Caja: un celular, tablet o PC vinculado con su propio token (RF-001-07).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $name
 * @property string $prefix
 * @property string|null $token_hash
 * @property string|null $device_name
 * @property RegisterPlatform|null $platform
 * @property string|null $app_version
 * @property \Illuminate\Support\Carbon|null $linked_at
 * @property \Illuminate\Support\Carbon|null $revoked_at
 * @property \Illuminate\Support\Carbon|null $last_seen_at
 * @property \Illuminate\Support\Carbon|null $last_synced_at
 * @property-read Merchant $merchant
 */
class Register extends Model implements AuditableContract
{
    use Auditable;
    use BelongsToMerchant;

    /** @use HasFactory<RegisterFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'name',
        'prefix',
    ];

    /**
     * @var list<string>
     */
    protected $hidden = [
        'token_hash',
    ];

    /**
     * @var list<string>
     */
    protected array $auditExclude = [
        'token_hash',
        'last_seen_at',
        'last_synced_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'platform' => RegisterPlatform::class,
            'linked_at' => 'datetime',
            'revoked_at' => 'datetime',
            'last_seen_at' => 'datetime',
            'last_synced_at' => 'datetime',
        ];
    }

    /**
     * @return HasMany<RegisterLinkCode, $this>
     */
    public function linkCodes(): HasMany
    {
        return $this->hasMany(RegisterLinkCode::class);
    }

    /**
     * Lleva mas de un dia sin subir eventos (RF-004-08).
     */
    public function isStale(): bool
    {
        if ($this->linked_at === null || $this->revoked_at !== null) {
            return false;
        }

        $since = $this->last_synced_at ?? $this->linked_at;

        return $since->lt(now()->subHours(config()->integer('pos.stale_after_hours')));
    }

    /**
     * Cajas vinculadas que llevan mas de un dia sin sincronizar.
     *
     * @param  Builder<Register>  $query
     */
    #[Scope]
    protected function stale(Builder $query): void
    {
        $limit = now()->subHours(config()->integer('pos.stale_after_hours'));

        $query->whereNotNull('linked_at')
            ->whereNull('revoked_at')
            ->where(function (Builder $query) use ($limit): void {
                $query->where('last_synced_at', '<', $limit)
                    ->orWhere(fn (Builder $query): Builder => $query->whereNull('last_synced_at')->where('linked_at', '<', $limit));
            });
    }

    public function status(): RegisterStatus
    {
        if ($this->revoked_at !== null) {
            return RegisterStatus::Revoked;
        }

        return $this->linked_at !== null ? RegisterStatus::Linked : RegisterStatus::Pending;
    }
}
