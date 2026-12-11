<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Controllers;

use App\Actions\Sync\IngestEvents;
use App\Http\Api\V1\Requests\UploadEventsRequest;
use App\Support\Tenancy\Tenant;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Carbon;

/**
 * `POST /api/v1/events`: la caja sube un lote de eventos (spec 004).
 */
final readonly class EventsController
{
    public function __construct(private Tenant $tenant, private IngestEvents $ingest) {}

    public function __invoke(UploadEventsRequest $request): JsonResponse
    {
        $register = $this->tenant->register();

        abort_if($register === null, 401);

        /** @var list<array<string, mixed>> $events */
        $events = $request->validated('events');

        $results = $this->ingest->handle(
            $register,
            $events,
            Carbon::parse($request->string('sent_at')->toString()),
        );

        return new JsonResponse([
            'server_time' => now()->toIso8601ZuluString(),
            'results' => $results,
        ]);
    }
}
