<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\PaymentMethod;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;

/**
 * `shift.closed`: lo contado al cerrar (RF-006-06, RF-006-09). La nube
 * guarda lo contado y recalcula lo esperado desde los hechos.
 */
final class ShiftClosed implements EventHandler
{
    use FindsOpenShift;

    public function rules(): array
    {
        $rules = [
            'shift_id' => ['required', 'string', 'ulid'],
            'counted' => ['required', 'array'],
            'expected' => ['sometimes', 'array'],
        ];

        foreach (PaymentMethod::cases() as $method) {
            $rules['counted.'.$method->value] = ['sometimes', 'integer', 'min:0'];
        }

        return $rules;
    }

    public function handle(RegisterEvent $event): void
    {
        $shift = $this->openShift($event);

        /** @var array<string, mixed> $raw */
        $raw = $event->payload['counted'];
        $counted = [];
        foreach (PaymentMethod::cases() as $method) {
            $value = $raw[$method->value] ?? 0;
            $counted[$method->value] = is_int($value) ? $value : 0;
        }

        $shift->closed_by = $event->staff_member_id;
        $shift->closed_at = $event->correctedOccurredAt();
        $shift->counted = $counted;
        $shift->save();
    }
}
