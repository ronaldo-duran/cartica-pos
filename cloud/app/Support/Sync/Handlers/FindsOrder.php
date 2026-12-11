<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\OrderStatus;
use App\Enums\StaffRole;
use App\Models\Order;
use App\Models\RegisterEvent;
use App\Models\StaffMember;
use App\Support\Sync\RejectEvent;

/**
 * Busca el pedido del evento en la misma caja.
 */
trait FindsOrder
{
    private function order(RegisterEvent $event): Order
    {
        $order = Order::query()
            ->where('register_id', $event->register_id)
            ->find($event->payload['order_id'] ?? null);

        if (! $order instanceof Order) {
            throw new RejectEvent('unknown_order');
        }

        return $order;
    }

    private function openOrder(RegisterEvent $event): Order
    {
        $order = $this->order($event);

        if ($order->status !== OrderStatus::Open) {
            throw new RejectEvent('order_not_open');
        }

        return $order;
    }

    /**
     * La caja ya lo exige; la nube lo revisa otra vez (PA-003-02, PA-006-01).
     */
    private function requireOwner(RegisterEvent $event): void
    {
        $staff = $event->staff_member_id === null ? null : StaffMember::query()->find($event->staff_member_id);

        if (! $staff instanceof StaffMember || $staff->role !== StaffRole::Owner) {
            throw new RejectEvent('not_allowed');
        }
    }
}
