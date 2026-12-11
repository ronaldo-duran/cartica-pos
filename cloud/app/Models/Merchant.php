<?php

declare(strict_types=1);

namespace App\Models;

use App\Support\Menu\MenuVersion;
use App\Support\Photos\PhotoStore;
use Database\Factories\MerchantFactory;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use OwenIt\Auditing\Auditable;
use OwenIt\Auditing\Contracts\Auditable as AuditableContract;

/**
 * El comercio: la cuenta y el local (RF-001-04). Una cuenta es un local.
 *
 * No lleva el scope por comercio porque es el comercio mismo; el panel lo
 * limita al del dueno con su Policy y su consulta.
 *
 * @property string $id
 * @property string $name
 * @property string|null $tax_id
 * @property string|null $address
 * @property string|null $phone
 * @property string $timezone
 * @property int $menu_version
 * @property string|null $logo_path
 * @property string|null $breb_key
 * @property string|null $breb_qr_path
 * @property list<string>|null $breb_senders
 * @property string|null $breb_phrase
 * @property \Illuminate\Support\Carbon|null $created_at
 * @property \Illuminate\Support\Carbon|null $updated_at
 */
class Merchant extends Model implements AuditableContract
{
    use Auditable;

    /** @use HasFactory<MerchantFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'name',
        'tax_id',
        'address',
        'phone',
        'timezone',
        'logo_path',
        'breb_key',
        'breb_qr_path',
        'breb_senders',
        'breb_phrase',
    ];

    /**
     * Sin remitentes es null, no una lista vacia: guardar el formulario sin
     * tocarlos no cambia nada.
     *
     * @return Attribute<list<string>|null, list<string>|null>
     */
    protected function brebSenders(): Attribute
    {
        return Attribute::make(
            set: fn (?array $value): ?string => $value === null || $value === [] ? null : (string) json_encode(array_values($value)),
        );
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'breb_senders' => 'array',
        ];
    }

    protected static function booted(): void
    {
        // El logo viaja a Cartica con la carta (PA-002-01): sube la version
        // para que salga.
        static::updated(static function (Merchant $merchant): void {
            // El logo viaja a Cartica y los datos de Bre-B a las cajas (spec
            // 014), los dos con la carta: una sola subida de version.
            foreach (['logo_path', 'breb_qr_path'] as $image) {
                if ($merchant->wasChanged($image)) {
                    $old = $merchant->getOriginal($image);
                    PhotoStore::delete(is_string($old) ? $old : null);
                }
            }
            if ($merchant->wasChanged(['logo_path', 'breb_key', 'breb_qr_path', 'breb_senders', 'breb_phrase'])) {
                MenuVersion::bump($merchant->id);
            }
        });
    }

    /**
     * @return HasMany<User, $this>
     */
    public function users(): HasMany
    {
        return $this->hasMany(User::class);
    }

    /**
     * @return HasMany<StaffMember, $this>
     */
    public function staffMembers(): HasMany
    {
        return $this->hasMany(StaffMember::class);
    }

    /**
     * @return HasMany<Register, $this>
     */
    public function registers(): HasMany
    {
        return $this->hasMany(Register::class);
    }
}
