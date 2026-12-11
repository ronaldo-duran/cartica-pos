<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Controllers;

use App\Enums\RegisterPlatform;
use App\Models\AppRelease;
use App\Support\Tenancy\Tenant;
use Illuminate\Http\JsonResponse;

/**
 * `GET /api/v1/app-version`: ultima version publicada y minima compatible
 * para la plataforma de la caja (RF-009-03).
 */
final class AppVersionController
{
    public function __invoke(Tenant $tenant): JsonResponse
    {
        $platform = $tenant->register()->platform ?? RegisterPlatform::Android;
        $latest = AppRelease::latestFor($platform);

        return new JsonResponse([
            'platform' => $platform->value,
            'min_version' => AppRelease::minimumFor($platform),
            'latest' => $latest?->toApi(),
        ]);
    }
}
