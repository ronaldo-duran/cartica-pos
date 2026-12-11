<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\RegisterEvent;
use App\Models\Shift;
use App\Support\Sync\RejectEvent;

/**
 * El turno del evento debe ser de la misma caja y seguir abierto.
 */
trait FindsOpenShift
{
    private function openShift(RegisterEvent $event): Shift
    {
        $shift = Shift::query()
            ->where('register_id', $event->register_id)
            ->find($event->payload['shift_id'] ?? null);

        if (! $shift instanceof Shift) {
            throw new RejectEvent('unknown_shift');
        }

        if ($shift->closed_at !== null) {
            throw new RejectEvent('shift_closed');
        }

        return $shift;
    }
}
