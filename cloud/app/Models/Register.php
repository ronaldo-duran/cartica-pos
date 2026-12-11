<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\RegisterPlatform;
use App\Enums\RegisterStatus;
use App\Models\Concerns\BelongsToMerchant;
use Database\Factories\RegisterFactory;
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
        ];
    }

    /**
     * @return HasMany<RegisterLinkCode, $this>
     */
    public function linkCodes(): HasMany
    {
        return $this->hasMany(RegisterLinkCode::class);
    }

    public function status(): RegisterStatus
    {
        if ($this->revoked_at !== null) {
            return RegisterStatus::Revoked;
        }

        return $this->linked_at !== null ? RegisterStatus::Linked : RegisterStatus::Pending;
    }
}
