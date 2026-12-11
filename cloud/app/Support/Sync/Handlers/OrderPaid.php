<?php

declare(strict_types=1);

namespace App\Support\Sync\Handlers;

use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Models\Payment;
use App\Models\RegisterEvent;
use App\Models\Shift;
use App\Support\Inventory\Inventory;
use App\Support\Sync\EventHandler;
use App\Support\Sync\RejectEvent;
use Illuminate\Support\Carbon;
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
            'payments.*.confirmation' => ['nullable', 'required_if:payments.*.method,breb', 'in:sms,manual'],
            'payments.*.sms' => ['nullable', 'array'],
            'payments.*.sms.sender' => ['required_with:payments.*.sms', 'string', 'max:20'],
            'payments.*.sms.received_at' => ['required_with:payments.*.sms', 'date'],
            'payments.*.sms.reference_last4' => ['nullable', 'string', 'max:4'],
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

        /** @var list<array{method: string, amount: int, confirmation?: string|null, sms?: array{sender: string, received_at: string, reference_last4?: string|null}|null}> $payments */
        $payments = $payload['payments'];

        if (array_sum(array_column($payments, 'amount')) !== $payload['total']) {
            throw new RejectEvent('payment_mismatch');
        }

        $paidAt = $event->correctedOccurredAt();

        foreach ($payments as $payment) {
            $sms = $payment['sms'] ?? null;
            Payment::query()->create([
                'merchant_id' => $event->merchant_id,
                'order_id' => $order->id,
                'shift_id' => $shift->id,
                'method' => $payment['method'],
                'amount' => $payment['amount'],
                'confirmation' => $payment['confirmation'] ?? null,
                'sms_sender' => $sms['sender'] ?? null,
                'sms_received_at' => isset($sms['received_at']) ? Carbon::parse($sms['received_at']) : null,
                'sms_reference' => $sms['reference_last4'] ?? null,
                'paid_at' => $paidAt,
            ]);
        }

        $order->status = OrderStatus::Paid;
        $order->total = $payload['total'];
        $order->shift_id = $shift->id;
        $order->paid_at = $paidAt;
        $order->save();

        // El inventario se descuenta en la nube al llegar la venta (RF-016-03).
        app(Inventory::class)->applySale($order);
    }
}
