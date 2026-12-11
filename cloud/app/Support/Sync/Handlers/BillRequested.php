<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;

/**
 * `order.bill_requested`: el mesero o la caja pidio la cuenta (RF-012-05).
 * Agregar otro item la quita (ver ItemAdded).
 */
final class BillRequested implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);
        $order->update(['bill_requested_at' => $event->correctedOccurredAt()]);
    }
}
