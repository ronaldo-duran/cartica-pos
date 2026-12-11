<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\OrderItem;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;

/**
 * `order.sent`: una tanda salio a cocina (RF-003-05, spec 005).
 */
final class OrderSent implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'batch' => ['required', 'integer', 'min:1'],
            'item_ids' => ['required', 'array', 'list', 'min:1'],
            'item_ids.*' => ['string', 'ulid'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);

        OrderItem::query()
            ->where('order_id', $order->id)
            ->whereIn('id', $event->payload['item_ids'])
            ->whereNull('sent_at')
            ->update(['sent_at' => $event->correctedOccurredAt()]);
    }
}
