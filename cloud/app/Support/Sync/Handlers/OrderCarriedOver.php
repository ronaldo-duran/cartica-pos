<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;

/**
 * `order.carried_over`: un pedido abierto pasa al siguiente turno
 * (RF-006-08). El turno que abra despues lo adopta.
 */
final class OrderCarriedOver implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'from_shift_id' => ['required', 'string', 'ulid'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);
        $order->shift_id = null;
        $order->save();
    }
}
