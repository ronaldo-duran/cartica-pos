<?php

declare(strict_types=1);

namespace App\Support\Shifts;

use App\Enums\OrderStatus;
use App\Models\Payment;
use App\Models\Shift;

/**
 * Ventas cobradas del turno por medio de pago, sin pedidos anulados
 * (RF-006-07, CA-006-02).
 */
final class SalesByMethod
{
    /**
     * @return array<string, int>
     */
    public static function for(Shift $shift): array
    {
        $totals = [];

        $payments = Payment::query()
            ->where('shift_id', $shift->id)
            ->whereHas('order', fn ($query) => $query->where('status', '!=', OrderStatus::Voided->value))
            ->get();

        foreach ($payments as $payment) {
            $key = $payment->method->value;
            $totals[$key] = ($totals[$key] ?? 0) + $payment->amount;
        }

        return $totals;
    }
}
