<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\OrderItem;
use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;

/**
 * `order.item_added` (RF-003-02, RF-003-03). La nube recalcula el valor de
 * la linea con la misma formula que la caja.
 */
final class ItemAdded implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'item_id' => ['required', 'string', 'ulid'],
            'batch' => ['required', 'integer', 'min:1'],
            'product_id' => ['required', 'string', 'size:26'],
            'name' => ['required', 'string', 'max:120'],
            'unit_price' => ['required', 'integer', 'min:0'],
            'quantity' => ['required', 'integer', 'min:1', 'max:99'],
            'modifiers' => ['present', 'array', 'list'],
            'modifiers.*.option_id' => ['required', 'string', 'size:26'],
            'modifiers.*.name' => ['required', 'string', 'max:80'],
            'modifiers.*.price' => ['required', 'integer', 'min:0'],
            'note' => ['nullable', 'string', 'max:120'],
            'station_id' => ['nullable', 'string', 'size:26'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);
        $payload = $event->payload;

        if (OrderItem::query()->withoutGlobalScopes()->whereKey($payload['item_id'])->exists()) {
            throw new RejectEvent('item_exists');
        }

        /** @var list<array{option_id: string, name: string, price: int}> $modifiers */
        $modifiers = $payload['modifiers'];
        $extras = array_sum(array_column($modifiers, 'price'));

        OrderItem::query()->create([
            'id' => $payload['item_id'],
            'merchant_id' => $event->merchant_id,
            'order_id' => $order->id,
            'batch' => $payload['batch'],
            'product_id' => $payload['product_id'],
            'name' => $payload['name'],
            'unit_price' => $payload['unit_price'],
            'quantity' => $payload['quantity'],
            'modifiers' => $modifiers,
            'line_total' => ($event->int('unit_price') + (int) $extras) * $event->int('quantity'),
            'note' => $payload['note'] ?? null,
            'station_id' => $payload['station_id'] ?? null,
        ]);

        // Si piden algo mas, la cuenta pedida ya no vale (RF-012-05).
        if ($order->bill_requested_at !== null) {
            $order->update(['bill_requested_at' => null]);
        }
    }
}
