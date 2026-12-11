<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\OrderKind;
use App\Enums\OrderStatus;
use App\Models\Order;
use App\Models\RegisterEvent;
use App\Models\Shift;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;
use Illuminate\Validation\Rule;

/**
 * `order.created` (RF-003-01, RF-003-04, RF-003-08).
 */
final class OrderCreated implements EventHandler
{
    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'number' => ['required', 'string', 'max:16'],
            'sequence' => ['required', 'integer', 'min:1'],
            'shift_id' => ['nullable', 'string', 'ulid'],
            'kind' => ['required', Rule::enum(OrderKind::class)],
            'table_label' => ['nullable', 'required_if:kind,table', 'string', 'max:20'],
            'customer' => ['nullable', 'required_if:kind,delivery', 'array'],
            'customer.name' => ['required_with:customer', 'string', 'max:80'],
            'customer.phone' => ['required_with:customer', 'string', 'max:20'],
            'customer.address' => ['required_with:customer', 'string', 'max:160'],
            'delivery_fee' => ['required', 'integer', 'min:0'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $payload = $event->payload;

        if (Order::query()->withoutGlobalScopes()->whereKey($payload['order_id'])->exists()) {
            throw new RejectEvent('order_exists');
        }

        if (Order::query()->where('register_id', $event->register_id)->where('sequence', $payload['sequence'])->exists()) {
            throw new RejectEvent('sequence_taken');
        }

        $shiftId = $payload['shift_id'] ?? null;

        if ($shiftId !== null && ! Shift::query()->where('register_id', $event->register_id)->whereKey($shiftId)->exists()) {
            throw new RejectEvent('unknown_shift');
        }

        /** @var array{name?: string, phone?: string, address?: string}|null $customer */
        $customer = $payload['customer'] ?? null;
        $isDelivery = $payload['kind'] === OrderKind::Delivery->value;

        Order::query()->create([
            'id' => $payload['order_id'],
            'merchant_id' => $event->merchant_id,
            'register_id' => $event->register_id,
            'shift_id' => $shiftId,
            'number' => $payload['number'],
            'sequence' => $payload['sequence'],
            'kind' => $payload['kind'],
            'table_label' => $payload['kind'] === OrderKind::Table->value ? $payload['table_label'] : null,
            'customer_name' => $isDelivery ? ($customer['name'] ?? null) : null,
            'customer_phone' => $isDelivery ? ($customer['phone'] ?? null) : null,
            'customer_address' => $isDelivery ? ($customer['address'] ?? null) : null,
            'delivery_fee' => $isDelivery ? $payload['delivery_fee'] : 0,
            'status' => OrderStatus::Open,
            'created_by' => $event->staff_member_id,
            'created_at' => $event->correctedOccurredAt(),
        ]);
    }
}
