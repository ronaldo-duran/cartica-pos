<?php

declare(strict_types=1);

namespace App\Models\Concerns;

use App\Models\Merchant;
use App\Models\Scopes\MerchantScope;
use App\Support\Tenancy\Tenant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Aislamiento por comercio con global scope (RNF-001-01).
 *
 * Todo modelo con `merchant_id` usa este trait; lo exige una prueba de
 * arquitectura. Al crear, si no trae comercio, toma el de la peticion.
 *
 * @mixin Model
 */
trait BelongsToMerchant
{
    public static function bootBelongsToMerchant(): void
    {
        static::addGlobalScope(new MerchantScope);

        static::creating(static function (Model $model): void {
            if ($model->getAttribute('merchant_id') === null) {
                $model->setAttribute('merchant_id', app(Tenant::class)->merchantId());
            }
        });
    }

    /**
     * @return BelongsTo<Merchant, $this>
     */
    public function merchant(): BelongsTo
    {
        return $this->belongsTo(Merchant::class);
    }
}
