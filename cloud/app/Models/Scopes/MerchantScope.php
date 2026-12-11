<?php

declare(strict_types=1);

namespace App\Models\Scopes;

use App\Support\Tenancy\Tenant;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Scope;

/**
 * Filtra toda consulta por el comercio de la peticion (RNF-001-01).
 */
final class MerchantScope implements Scope
{
    /**
     * @param  Builder<Model>  $builder
     */
    public function apply(Builder $builder, Model $model): void
    {
        $merchantId = app(Tenant::class)->merchantId();

        if ($merchantId === null) {
            return;
        }

        $builder->where($model->qualifyColumn('merchant_id'), $merchantId);
    }
}
