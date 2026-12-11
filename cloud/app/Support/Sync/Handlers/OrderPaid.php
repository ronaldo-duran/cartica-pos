<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Models\Payment;
use App\Models\RegisterEvent;
use App\Models\Shift;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;
use Illuminate\Validation\Rule;

/**
 * `order.paid`: cobro con uno o varios medios (RF-003-07). Los pagos deben
 * sumar el total; el efectivo llega ya sin vueltas.
 */
final class OrderPaid implements EventHandler
{
    use FindsOrder;

    public function rules(): array
    {
        return [
            'order_id' => ['required', 'string', 'ulid'],
            'shift_id' => ['required', 'string', 'ulid'],
            'total' => ['required', 'integer', 'min:0'],
            'payments' => ['present', 'array', 'list'],
            'payments.*.method' => ['required', Rule::enum(PaymentMethod::class)],
            'payments.*.amount' => ['required', 'integer', 'min:1'],
            'cash_tendered' => ['required', 'integer', 'min:0'],
            'change' => ['required', 'integer', 'min:0'],
        ];
    }

    public function handle(RegisterEvent $event): void
    {
        $order = $this->openOrder($event);
        $payload = $event->payload;

        $shift = Shift::query()
            ->where('register_id', $event->register_id)
            ->whereNull('closed_at')
            ->find($payload['shift_id']);

        if (! $shift instanceof Shift) {
            throw new RejectEvent('unknown_shift');
        }

        /** @var list<array{method: string, amount: int}> $payments */
        $payments = $payload['payments'];

        if (array_sum(array_column($payments, 'amount')) !== $payload['total']) {
            throw new RejectEvent('payment_mismatch');
        }

        $paidAt = $event->correctedOccurredAt();

        foreach ($payments as $payment) {
            Payment::query()->create([
                'merchant_id' => $event->merchant_id,
                'order_id' => $order->id,
                'shift_id' => $shift->id,
                'method' => $payment['method'],
                'amount' => $payment['amount'],
                'paid_at' => $paidAt,
            ]);
        }

        $order->status = OrderStatus::Paid;
        $order->total = $payload['total'];
        $order->shift_id = $shift->id;
        $order->paid_at = $paidAt;
        $order->save();
    }
}
