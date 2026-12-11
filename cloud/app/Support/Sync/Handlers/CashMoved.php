<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\CashDirection;
use App\Models\CashMovement;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;
use Illuminate\Validation\Rule;

/**
 * `cash.moved`: entrada o salida de efectivo con motivo (RF-006-03).
 */
final class CashMoved implements EventHandler
{
    use FindsOpenShift;

    public function rules(): array
    {
        return [
            'shift_id' => ['required', 'string', 'ulid'],
            'movement_id' => ['required', 'string', 'ulid'],
            'direction' => ['required', Rule::enum(CashDirection::class)],
            'amount' => ['required', 'integer', 'min:1'],
            'reason' => ['required', 'string', 'max:120'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $shift = $this->openShift($event);

        CashMovement::query()->create([
            'id' => $event->payload['movement_id'],
            'merchant_id' => $event->merchant_id,
            'shift_id' => $shift->id,
            'staff_member_id' => $event->staff_member_id,
            'direction' => $event->payload['direction'],
            'amount' => $event->payload['amount'],
            'reason' => $event->payload['reason'],
            'occurred_at' => $event->correctedOccurredAt(),
        ]);
    }
}
