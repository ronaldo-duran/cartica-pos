<?php

declare(strict_types=1);

namespace App\Actions\Sync;

use App\Models\Register;
use App\Models\RegisterEvent;
use App\Models\RejectedEvent;
use App\Models\StaffMember;
use App\Support\Sync\EventHandlers;
use App\Support\Sync\RejectEvent;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;

/**
 * Recibe un lote de eventos de una caja (RF-004-03 a RF-004-06).
 *
 * Cada evento se acepta, se reconoce como repetido o se rechaza por su
 * cuenta: uno malo no tumba a los demas. Cada aceptado se guarda junto con
 * su efecto en una transaccion.
 */
final readonly class IngestEvents
{
    public function __construct(private EventHandlers $handlers) {}

    /**
     * @param  list<array<string, mixed>>  $events
     * @return list<array{id: string, status: string, error?: string}>
     */
    public function handle(Register $register, array $events, Carbon $sentAt): array
    {
        $now = Carbon::now();
        $skew = (int) round($now->diffInSeconds($sentAt, false));
        $needsReview = abs($skew) > config()->integer('pos.max_clock_skew_seconds');

        $ids = array_values(array_filter(array_map(
            static fn (array $event): mixed => $event['id'] ?? null,
            $events,
        ), is_string(...)));

        /** @var array<string, string> $known */
        $known = RegisterEvent::query()
            ->withoutGlobalScopes()
            ->whereIn('id', $ids)
            ->pluck('register_id', 'id')
            ->all();

        $results = [];

        foreach ($events as $event) {
            $id = is_string($event['id'] ?? null) ? $event['id'] : '';

            if (isset($known[$id])) {
                $results[] = $known[$id] === $register->id
                    ? ['id' => $id, 'status' => 'duplicate']
                    : $this->reject($register, $event, 'id_conflict');

                continue;
            }

            $error = $this->validate($register, $event);

            if ($error !== null) {
                $results[] = $this->reject($register, $event, $error);

                continue;
            }

            try {
                DB::transaction(function () use ($register, $event, $now, $skew, $needsReview): void {
                    $model = RegisterEvent::query()->create([
                        'id' => $event['id'],
                        'merchant_id' => $register->merchant_id,
                        'register_id' => $register->id,
                        'staff_member_id' => $event['staff_id'] ?? null,
                        'type' => $event['type'],
                        'schema_version' => $event['schema_version'],
                        'occurred_at' => Carbon::parse(self::string($event['occurred_at'] ?? null))->utc(),
                        'received_at' => $now,
                        'clock_skew_seconds' => $skew,
                        'needs_review' => $needsReview,
                        'payload' => $event['payload'],
                    ]);

                    $handler = $this->handlers->for($model->type);
                    assert($handler !== null);
                    $handler->handle($model);
                });
            } catch (RejectEvent $rejection) {
                $results[] = $this->reject($register, $event, $rejection->error);

                continue;
            }

            $known[$id] = $register->id;
            $results[] = ['id' => $id, 'status' => 'accepted'];
        }

        $register->last_synced_at = $now;
        $register->saveQuietly();

        return $results;
    }

    /**
     * @param  array<string, mixed>  $event
     */
    private function validate(Register $register, array $event): ?string
    {
        $envelope = Validator::make($event, [
            'id' => ['required', 'string', 'ulid'],
            'type' => ['required', 'string', 'max:64'],
            'schema_version' => ['required', 'integer'],
            'occurred_at' => ['required', 'date'],
            'staff_id' => ['nullable', 'string', 'size:26'],
            'payload' => ['present', 'array'],
        ]);

        if ($envelope->fails()) {
            return 'invalid_envelope: '.implode(', ', $envelope->errors()->keys());
        }

        if (! in_array($event['schema_version'], config()->array('pos.event_schema_versions'), true)) {
            return 'unsupported_schema';
        }

        $handler = $this->handlers->for(self::string($event['type']));

        if ($handler === null) {
            return 'unknown_type';
        }

        $staffId = $event['staff_id'] ?? null;

        if ($staffId !== null && ! StaffMember::query()->whereKey($staffId)->where('merchant_id', $register->merchant_id)->exists()) {
            return 'unknown_staff';
        }

        $payload = Validator::make(is_array($event['payload']) ? $event['payload'] : [], $handler->rules());

        if ($payload->fails()) {
            return 'invalid_payload: '.implode(', ', $payload->errors()->keys());
        }

        return null;
    }

    /**
     * @param  array<string, mixed>  $event
     * @return array{id: string, status: string, error: string}
     */
    private function reject(Register $register, array $event, string $error): array
    {
        $id = mb_substr(is_scalar($event['id'] ?? null) ? (string) $event['id'] : '', 0, 64);
        $type = is_string($event['type'] ?? null) ? mb_substr($event['type'], 0, 64) : null;

        RejectedEvent::query()->updateOrCreate(
            ['register_id' => $register->id, 'event_id' => $id],
            ['merchant_id' => $register->merchant_id, 'type' => $type, 'error' => mb_substr($error, 0, 255), 'raw' => $event],
        );

        return ['id' => $id, 'status' => 'rejected', 'error' => $error];
    }

    private static function string(mixed $value): string
    {
        return is_string($value) ? $value : '';
    }
}
