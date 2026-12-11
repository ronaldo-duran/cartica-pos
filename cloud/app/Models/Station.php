<?php

declare(strict_types=1);

namespace App\Models;

use App\Models\Concerns\BelongsToMerchant;
use App\Models\Concerns\BumpsMenuVersion;
use Database\Factories\StationFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

/**
 * Estacion de destino de la comanda: cocina, bar, parrilla (RF-002-02,
 * PA-002-02). Cada comercio crea las suyas; la cuenta nace con "Cocina".
 *
 * @property string $id
 * @property string $merchant_id
 * @property string $name
 * @property int $position
 */
class Station extends Model
{
    use BelongsToMerchant;
    use BumpsMenuVersion;

    /** @use HasFactory<StationFactory> */
    use HasFactory;

    use HasUlids;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'merchant_id',
        'name',
        'position',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return ['position' => 'integer'];
    }
}
