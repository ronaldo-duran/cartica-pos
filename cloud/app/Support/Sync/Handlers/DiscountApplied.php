<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Models\RegisterEvent;
use App\Support\Sync\EventHandler;

/**
 * `order.discount_applied`: descuento manual con motivo, solo el dueno
 * (RF-003-09, PA-003-02).
 */
final class DiscountApplied implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'kind' => ['required', 'in:amount,percent'],
            'value' => ['required', 'integer', 'min:1'],
            'amount' => ['required', 'integer', 'min:0'],
            'reason' => ['required', 'string', 'max:120'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);
        $this->requireOwner($event);

        $order->discount = $event->int('amount');
        $order->discount_reason = $event->text('reason');
        $order->save();
    }
}
