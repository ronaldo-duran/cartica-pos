<?php

declare(strict_types=1);

namespace App\Support\Reports;

use App\Enums\OrderKind;
use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\Register;
use App\Models\RegisterEvent;
use App\Models\Shift;
use App\Support\Shifts\ShiftLedger;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Carbon;

/**
 * Reporte del dueno calculado desde lo que llego de las cajas (spec 007).
 * Las sumas se hacen en PHP sobre columnas puntuales: igual en los dos
 * motores y sin SQL crudo.
 */
final readonly class SalesReport
{
    /**
     * @param  array<string, int>  $byMethod
     * @param  array<string, int>  $byKind
     * @param  array<int, int>  $byHour
     * @param  list<array{name: string, units: int, value: int}>  $products
     * @param  list<array{name: string, units: int, value: int}>  $modifiers
     * @param  list<array{at: string, register: string, staff: string, kind: string, detail: string, reason: string}>  $control
     * @param  list<array{register: string, closed_at: string, closer: string, expected: int, counted: int, difference: int}>  $closings
     * @param  list<string>  $unsynced
     * @param  list<array{date: string, number: string, register: string, kind: string, total: int, cash: int, transfer: int, card: int}>  $orders
     */
    private function __construct(
        public ReportRange $range,
        public int $total,
        public int $count,
        public array $byMethod,
        public array $byKind,
        public array $byHour,
        public array $products,
        public array $modifiers,
        public array $control,
        public array $closings,
        public array $unsynced,
        public array $orders,
    ) {}

    public static function for(ReportRange $range): self
    {
        $orders = self::scoped(Order::query(), $range)
            ->where('status', OrderStatus::Paid->value)
            ->where('paid_at', '>=', $range->start)
            ->where('paid_at', '<', $range->end)
            ->with('register:id,name')
            ->orderBy('paid_at')
            ->get(['id', 'register_id', 'number', 'kind', 'total', 'paid_at']);

        $ids = array_values($orders->map(fn (Order $order): string => $order->id)->all());
        $byOrder = [];
        foreach (array_chunk($ids, 500) as $chunk) {
            // Sin hidratar modelos: son miles de filas (RNF-007-01).
            foreach (Payment::query()->whereIn('order_id', $chunk)->toBase()->get(['order_id', 'method', 'amount']) as $payment) {
                /** @var object{order_id: string, method: string, amount: int|string} $payment */
                $byOrder[$payment->order_id][$payment->method] = ($byOrder[$payment->order_id][$payment->method] ?? 0) + (int) $payment->amount;
            }
        }

        $byMethod = array_fill_keys(array_map(fn (PaymentMethod $m): string => $m->value, PaymentMethod::cases()), 0);
        $byKind = array_fill_keys(array_map(fn (OrderKind $k): string => $k->value, OrderKind::cases()), 0);
        $byHour = array_fill(0, 24, 0);
        $rows = [];
        $total = 0;

        foreach ($orders as $order) {
            $amount = $order->total ?? 0;
            /** @var Carbon $paidAt */
            $paidAt = $order->paid_at;
            $local = $range->local($paidAt);
            $total += $amount;
            $byKind[$order->kind->value] += $amount;
            $byHour[(int) $local->format('G')] += $amount;
            $methods = $byOrder[$order->id] ?? [];
            foreach ($methods as $method => $value) {
                $byMethod[$method] += $value;
            }
            $rows[] = [
                'date' => $local->format('Y-m-d H:i'),
                'number' => $order->number,
                'register' => $order->register->name,
                'kind' => $order->kind->label(),
                'total' => $amount,
                'cash' => $methods[PaymentMethod::Cash->value] ?? 0,
                'transfer' => $methods[PaymentMethod::Transfer->value] ?? 0,
                'card' => $methods[PaymentMethod::Card->value] ?? 0,
            ];
        }

        [$products, $modifiers] = self::products($ids);

        return new self(
            $range,
            $total,
            count($rows),
            $byMethod,
            $byKind,
            $byHour,
            $products,
            $modifiers,
            self::control($range),
            self::closings($range),
            self::unsynced($range),
            $rows,
        );
    }

    public function average(): int
    {
        return $this->count === 0 ? 0 : intdiv($this->total, $this->count);
    }

    /**
     * @param  'units'|'value'  $by
     * @return list<array{name: string, units: int, value: int}>
     */
    public function productsBy(string $by): array
    {
        return self::sorted($this->products, $by);
    }

    /**
     * @template TModel of \Illuminate\Database\Eloquent\Model
     *
     * @param  Builder<TModel>  $query
     * @return Builder<TModel>
     */
    private static function scoped(Builder $query, ReportRange $range): Builder
    {
        return $range->registerId === null ? $query : $query->where('register_id', $range->registerId);
    }

    /**
     * Unidades y valor por producto y por adicional, sin items quitados.
     *
     * @param  list<string>  $orderIds
     * @return array{0: list<array{name: string, units: int, value: int}>, 1: list<array{name: string, units: int, value: int}>}
     */
    private static function products(array $orderIds): array
    {
        $products = [];
        $modifiers = [];

        foreach (array_chunk($orderIds, 500) as $chunk) {
            $items = OrderItem::query()
                ->whereIn('order_id', $chunk)
                ->whereNull('removed_at')
                ->toBase()
                ->get(['product_id', 'name', 'quantity', 'line_total', 'modifiers']);

            foreach ($items as $item) {
                /** @var object{product_id: string, name: string, quantity: int|string, line_total: int|string, modifiers: string} $item */
                $quantity = (int) $item->quantity;
                $products[$item->product_id] ??= ['name' => $item->name, 'units' => 0, 'value' => 0];
                $products[$item->product_id]['units'] += $quantity;
                $products[$item->product_id]['value'] += (int) $item->line_total;

                foreach (self::modifiers($item->modifiers) as [$name, $price]) {
                    $modifiers[$name] ??= ['name' => $name, 'units' => 0, 'value' => 0];
                    $modifiers[$name]['units'] += $quantity;
                    $modifiers[$name]['value'] += $price * $quantity;
                }
            }
        }

        return [self::sorted(array_values($products), 'units'), self::sorted(array_values($modifiers), 'units')];
    }

    /**
     * Nombre y precio de los adicionales guardados como JSON en el item.
     *
     * @return list<array{0: string, 1: int}>
     */
    private static function modifiers(string $json): array
    {
        $decoded = json_decode($json, true);
        $list = [];
        foreach (is_array($decoded) ? $decoded : [] as $modifier) {
            if (is_array($modifier) && is_string($modifier['name'] ?? null) && is_int($modifier['price'] ?? null)) {
                $list[] = [$modifier['name'], $modifier['price']];
            }
        }

        return $list;
    }

    /**
     * De mayor a menor; empates por nombre.
     *
     * @param  list<array{name: string, units: int, value: int}>  $list
     * @param  'units'|'value'  $by
     * @return list<array{name: string, units: int, value: int}>
     */
    private static function sorted(array $list, string $by): array
    {
        usort($list, static fn (array $a, array $b): int => [$b[$by], $a['name']] <=> [$a[$by], $b['name']]);

        return $list;
    }

    /**
     * Anulaciones, descuentos, items quitados y movimientos de efectivo, con
     * autor, caja, hora y motivo (RF-007-04). Salen de los eventos.
     *
     * @return list<array{at: string, register: string, staff: string, kind: string, detail: string, reason: string}>
     */
    private static function control(ReportRange $range): array
    {
        $labels = [
            'order.voided' => 'Anulacion',
            'order.discount_applied' => 'Descuento',
            'order.item_removed' => 'Item quitado',
            'cash.moved' => 'Movimiento de efectivo',
        ];

        $events = self::scoped(RegisterEvent::query(), $range)
            ->whereIn('type', array_keys($labels))
            ->where('occurred_at', '>=', $range->start)
            ->where('occurred_at', '<', $range->end)
            ->with(['register:id,name', 'staffMember:id,name'])
            ->orderBy('occurred_at')
            ->orderBy('id')
            ->get();

        $orderIds = $events->map(fn (RegisterEvent $e): mixed => $e->payload['order_id'] ?? null)->filter()->unique()->values()->all();
        $numbers = Order::query()->whereIn('id', $orderIds)->get(['id', 'number'])
            ->mapWithKeys(fn (Order $order): array => [$order->id => $order->number])
            ->all();

        $rows = [];
        foreach ($events as $event) {
            $payload = $event->payload;
            $order = $numbers[$event->text('order_id') ?? ''] ?? '';
            $detail = match ($event->type) {
                'order.voided' => $order.(($payload['was_paid'] ?? false) === true ? ' (cobrado)' : ''),
                'order.discount_applied' => $order.' · '.self::money($event->int('amount')),
                'order.item_removed' => $order,
                default => (($payload['direction'] ?? '') === 'in' ? 'Entrada ' : 'Salida ').self::money($event->int('amount')),
            };
            $rows[] = [
                'at' => $range->local($event->occurred_at)->format('Y-m-d H:i'),
                'register' => $event->register->name,
                'staff' => $event->staffMember->name ?? '—',
                'kind' => $labels[$event->type],
                'detail' => $detail,
                'reason' => $event->text('reason') ?? '',
            ];
        }

        return $rows;
    }

    /**
     * Cierres con esperado, contado y diferencia sumando todos los medios
     * (RF-007-05).
     *
     * @return list<array{register: string, closed_at: string, closer: string, expected: int, counted: int, difference: int}>
     */
    private static function closings(ReportRange $range): array
    {
        $shifts = self::scoped(Shift::query(), $range)
            ->whereNotNull('closed_at')
            ->where('closed_at', '>=', $range->start)
            ->where('closed_at', '<', $range->end)
            ->with(['register:id,name', 'closer:id,name', 'cashMovements'])
            ->orderBy('closed_at')
            ->get();

        $rows = [];
        foreach ($shifts as $shift) {
            $ledger = ShiftLedger::for($shift);
            $expected = 0;
            $counted = 0;
            foreach (PaymentMethod::cases() as $method) {
                $expected += $ledger->expected($method);
                $counted += $ledger->counted($shift, $method) ?? 0;
            }
            /** @var Carbon $closedAt */
            $closedAt = $shift->closed_at;
            $rows[] = [
                'register' => $shift->register->name,
                'closed_at' => $range->local($closedAt)->format('Y-m-d H:i'),
                'closer' => $shift->closer->name ?? '—',
                'expected' => $expected,
                'counted' => $counted,
                'difference' => $counted - $expected,
            ];
        }

        return $rows;
    }

    /**
     * Cajas que pueden tener ventas del rango sin subir (RF-007-06): llevan
     * mas de 15 minutos sin sincronizar antes del final del rango.
     *
     * @return list<string>
     */
    private static function unsynced(ReportRange $range): array
    {
        $limit = $range->end->min(now()->toImmutable())->subMinutes(15);

        return array_values(Register::query()
            ->when($range->registerId !== null, fn (Builder $q): Builder => $q->whereKey($range->registerId))
            ->whereNotNull('linked_at')
            ->whereNull('revoked_at')
            ->where('linked_at', '<', $range->end)
            ->where(fn (Builder $q): Builder => $q->whereNull('last_synced_at')->orWhere('last_synced_at', '<', $limit))
            ->orderBy('name')
            ->get(['id', 'name', 'last_synced_at'])
            ->map(fn (Register $r): string => $r->last_synced_at === null
                ? $r->name.' (nunca ha sincronizado)'
                : $r->name.' (ultima vez '.$range->local($r->last_synced_at)->format('d/m H:i').')')
            ->all());
    }

    private static function money(int $pesos): string
    {
        return '$ '.number_format($pesos, 0, ',', '.');
    }
}
