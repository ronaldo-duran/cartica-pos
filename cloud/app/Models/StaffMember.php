<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\StaffRole;
use App\Models\Concerns\BelongsToMerchant;
use Database\Factories\StaffMemberFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use OwenIt\Auditing\Auditable;
use OwenIt\Auditing\Contracts\Auditable as AuditableContract;

/**
 * Persona que usa la caja con un PIN y un rol (RF-001-05).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $name
 * @property StaffRole $role
 * @property string $pin_hash
 * @property bool $is_active
 * @property \Illuminate\Support\Carbon|null $created_at
 * @property \Illuminate\Support\Carbon|null $updated_at
 * @property-read Merchant $merchant
 */
class StaffMember extends Model implements AuditableContract
{
    use Auditable;
    use BelongsToMerchant;

    /** @use HasFactory<StaffMemberFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * El PIN entra solo por las acciones, que lo validan y lo cifran.
     *
     * @var list<string>
     */
    protected $fillable = [
        'name',
        'role',
        'is_active',
    ];

    /**
     * @var list<string>
     */
    protected $hidden = [
        'pin_hash',
    ];

    /**
     * @var list<string>
     */
    protected array $auditExclude = [
        'pin_hash',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'role' => StaffRole::class,
            'is_active' => 'boolean',
        ];
    }
}
