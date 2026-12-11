<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\RegisterEvent;
use App\Models\Shift;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;

/**
 * `shift.opened` (RF-006-01, RF-006-02).
 */
final class ShiftOpened implements EventHandler
{
    public function rules(): array
    {
        return [
            'shift_id' => ['required', 'string', 'ulid'],
            'opening_cash' => ['required', 'integer', 'min:0'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $shiftId = $event->payload['shift_id'];

        if (Shift::query()->withoutGlobalScopes()->whereKey($shiftId)->exists()) {
            throw new RejectEvent('shift_exists');
        }

        if (Shift::query()->where('register_id', $event->register_id)->whereNull('closed_at')->exists()) {
            throw new RejectEvent('shift_already_open');
        }

        Shift::query()->create([
            'id' => $shiftId,
            'merchant_id' => $event->merchant_id,
            'register_id' => $event->register_id,
            'opened_by' => $event->staff_member_id,
            'opened_at' => $event->correctedOccurredAt(),
            'opening_cash' => $event->payload['opening_cash'],
        ]);
    }
}
