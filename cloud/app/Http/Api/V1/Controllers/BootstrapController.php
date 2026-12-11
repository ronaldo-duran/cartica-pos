<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Controllers;

use App\Http\Api\V1\Resources\BootstrapPayload;
use App\Support\Tenancy\Tenant;
use Illuminate\Http\JsonResponse;

/**
 * `GET /api/v1/bootstrap`: la caja refresca su comercio y sus personas.
 */
final readonly class BootstrapController
{
    public function __construct(private Tenant $tenant) {}

    public function __invoke(): JsonResponse
    {
        $register = $this->tenant->register();

        abort_if($register === null, 401);

        return new JsonResponse(BootstrapPayload::for($register));
    }
}
