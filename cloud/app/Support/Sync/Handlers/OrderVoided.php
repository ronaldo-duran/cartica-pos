<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\OrderStatus;
use App\Models\RegisterEvent;
use App\Support\Inventory\Inventory;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;

/**
 * `order.voided`: anulacion con motivo. Un cobrado solo lo anula el dueno
 * (RF-006-04, PA-006-01). Los pagos quedan, pero no suman (CA-006-02).
 */
final class OrderVoided implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'was_paid' => ['required', 'boolean'],
            'reason' => ['required', 'string', 'max:120'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->order($event);

        if ($order->status === OrderStatus::Voided) {
            throw new RejectEvent('order_not_open');
        }

        if ($order->status === OrderStatus::Paid) {
            $this->requireOwner($event);
        }

        $order->status = OrderStatus::Voided;
        $order->voided_at = $event->correctedOccurredAt();
        $order->void_reason = $event->text('reason');
        $order->save();

        // Un cobro anulado devuelve lo que desconto (spec 016).
        app(Inventory::class)->reverseSale($order);
    }
}
