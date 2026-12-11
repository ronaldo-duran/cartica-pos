<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Controllers;

use App\Http\Api\V1\Resources\MenuSnapshot;
use App\Support\Tenancy\Tenant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * `GET /api/v1/menu?since=N`: la carta si cambio desde la version N
 * (RF-002-06).
 */
final readonly class MenuController
{
    public function __construct(private Tenant $tenant) {}

    public function __invoke(Request $request): JsonResponse
    {
        $merchantId = $this->tenant->merchantId();

        abort_if($merchantId === null, 401);

        $since = filter_var($request->query('since', '-1'), FILTER_VALIDATE_INT);

        return new JsonResponse(MenuSnapshot::for($merchantId, is_int($since) ? $since : -1));
    }
}
