<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Controllers;

use App\Models\AppRelease;
use App\Support\Tenancy\Tenant;
use Illuminate\Http\JsonResponse;

/**
 * `GET /api/v1/ping`: hora del servidor, para que la caja mida el desfase de
 * su reloj, y version minima de la app (spec 009).
 */
final class PingController
{
    public function __invoke(Tenant $tenant): JsonResponse
    {
        return new JsonResponse([
            'server_time' => now()->toIso8601ZuluString(),
            'min_app_version' => AppRelease::minimumFor($tenant->register()?->platform),
        ]);
    }
}
