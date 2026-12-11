<?php

declare(strict_types=1);

namespace App\Support\Shifts;

use App\Enums\CashDirection;
use App\Enums\PaymentMethod;
use App\Models\Shift;

/**
 * Cuadre de un turno calculado desde los hechos guardados, nunca desde un
 * total aparte (RNF-006-01). Misma formula que la caja (RF-006-07).
 */
final readonly class ShiftLedger
{
    /**
     * @param  array<string, int>  $sales  ventas por medio de pago
     */
    private function __construct(
        public int $openingCash,
        public int $cashIn,
        public int $cashOut,
        public array $sales,
    ) {}

    public static function for(Shift $shift): self
    {
        $in = 0;
        $out = 0;

        foreach ($shift->cashMovements()->get() as $movement) {
            if ($movement->direction === CashDirection::In) {
                $in += $movement->amount;
            } else {
                $out += $movement->amount;
            }
        }

        return new self($shift->opening_cash, $in, $out, SalesByMethod::for($shift));
    }

    public function expected(PaymentMethod $method): int
    {
        $sales = $this->sales[$method->value] ?? 0;

        return $method === PaymentMethod::Cash
            ? $this->openingCash + $sales + $this->cashIn - $this->cashOut
            : $sales;
    }

    public function counted(Shift $shift, PaymentMethod $method): ?int
    {
        $counted = $shift->counted;

        return $counted === null ? null : ($counted[$method->value] ?? 0);
    }

    public function difference(Shift $shift, PaymentMethod $method): ?int
    {
        $counted = $this->counted($shift, $method);

        return $counted === null ? null : $counted - $this->expected($method);
    }

    public function totalSales(): int
    {
        return array_sum($this->sales);
    }
}
