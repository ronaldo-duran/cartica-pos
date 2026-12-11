<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Prueba de que el dueno acepto un documento legal (RF-001-01): cual, que
 * version, el hash del texto exacto, la IP y la fecha.
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $user_id
 * @property string $document
 * @property string $version
 * @property string $text_hash
 * @property string|null $ip_address
 * @property \Illuminate\Support\Carbon $accepted_at
 */
class LegalAcceptance extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'user_id',
        'document',
        'version',
        'text_hash',
        'ip_address',
        'accepted_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'accepted_at' => 'datetime',
        ];
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
