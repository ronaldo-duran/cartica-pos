<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;

/**
 * Comercio del POS conectado con su comercio de Cartica (HU-008-01). El
 * token va cifrado y nunca se muestra (RNF-008-01).
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $token
 * @property string $cartica_merchant_id
 * @property string $cartica_name
 * @property string|null $menu_url
 * @property int|null $product_limit
 * @property int|null $published_version
 * @property Carbon|null $published_at
 * @property string|null $last_error
 * @property Carbon|null $last_error_at
 */
class CarticaConnection extends Model
{
    use BelongsToMerchant;
    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'token',
        'cartica_merchant_id',
        'cartica_name',
        'menu_url',
        'product_limit',
        'published_version',
        'published_at',
        'last_error',
        'last_error_at',
    ];

    /**
     * @var list<string>
     */
    protected $hidden = ['token'];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'token' => 'encrypted',
            'product_limit' => 'integer',
            'published_version' => 'integer',
            'published_at' => 'datetime',
            'last_error_at' => 'datetime',
        ];
    }

    public function failed(string $error): void
    {
        $this->forceFill(['last_error' => mb_substr($error, 0, 255), 'last_error_at' => now()])->save();
    }
}
