<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\OrderKind;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;

/**
 * `order.table_changed`: el pedido paso a otra mesa (RF-012-07).
 */
final class TableChanged implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'from' => ['required', 'string', 'max:20'],
            'to' => ['required', 'string', 'max:20'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);

        if ($order->kind !== OrderKind::Table) {
            throw new RejectEvent('not_a_table');
        }

        $order->update(['table_label' => $event->payload['to']]);
    }
}
