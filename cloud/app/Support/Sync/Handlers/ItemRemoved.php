<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\OrderItem;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;

/**
 * `order.item_removed`: quitar antes de enviar o anular un item enviado
 * con motivo (RF-006-04, RF-006-05). El item no se borra.
 */
final class ItemRemoved implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'item_id' => ['required', 'string', 'ulid'],
            'was_sent' => ['required', 'boolean'],
            'reason' => ['nullable', 'required_if:was_sent,true', 'string', 'max:120'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);

        $item = OrderItem::query()
            ->where('order_id', $order->id)
            ->whereNull('removed_at')
            ->find($event->payload['item_id']);

        if (! $item instanceof OrderItem) {
            throw new RejectEvent('unknown_item');
        }

        $item->removed_at = $event->correctedOccurredAt();
        $item->removed_reason = $event->text('reason');
        $item->removed_by = $event->staff_member_id;
        $item->save();
    }
}
