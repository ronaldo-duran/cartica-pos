<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Controllers;

use App\Actions\Registers\LinkRegister;
use App\Enums\RegisterPlatform;
use App\Http\Api\V1\Requests\LinkRegisterRequest;
use App\Http\Api\V1\Resources\BootstrapPayload;
use App\Support\Tenancy\Tenant;
use Illuminate\Http\JsonResponse;

/**
 * `POST /api/v1/registers/link` (RF-001-09).
 */
final readonly class LinkRegisterController
{
    public function __construct(private LinkRegister $linkRegister, private Tenant $tenant) {}

    public function __invoke(LinkRegisterRequest $request): JsonResponse
    {
        [$register, $token] = $this->linkRegister->handle(
            code: $request->string('code')->toString(),
            deviceName: $request->string('device_name')->toString(),
            platform: $request->enum('platform', RegisterPlatform::class) ?? RegisterPlatform::Android,
            appVersion: $request->string('app_version')->toString(),
        );

        $this->tenant->actAsRegister($register);

        return new JsonResponse(['token' => $token, ...BootstrapPayload::for($register)], 201);
    }
}
