<?php

declare(strict_types=1);

use App\Enums\PaymentMethod;
use App\Enums\StaffRole;
use App\Filament\Pages\Dashboard;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Models\Register;
use App\Models\Shift;
use App\Models\StaffMember;
use App\Models\User;
use App\Notifications\ShiftClosedSummary;
use App\Support\Reports\ReportRange;
use App\Support\Reports\SalesReport;
use App\Support\Shifts\ShiftLedger;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Livewire\Livewire;

/*
| Reportes del dueno (spec 007).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 23:00:00');
    $this->token = 'crt_'.str_repeat('r', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create(['name' => 'Caja 1']);
    $this->merchant = $this->register->merchant;
    $this->owner = User::factory()->for($this->merchant)->create();
    $this->cashier = StaffMember::factory()->for($this->merchant)->create(['name' => 'Ana']);
    $this->boss = StaffMember::factory()->for($this->merchant)->create(['name' => 'Don Luis', 'role' => StaffRole::Owner]);
    $this->shiftId = (string) Str::ulid();
    $this->sequence = 0;
});

/**
 * Pedido cobrado de punta a punta con eventos de la caja.
 *
 * @param  list<array{0: int, 1: int, 2?: list<array<string, mixed>>}>  $lines  precio, cantidad, adicionales
 * @param  array<string, int>  $payments
 * @return list<array<string, mixed>>
 */
function report_order(object $test, array $lines, array $payments, string $kind = 'counter', ?string $at = null): array
{
    $orderId = (string) Str::ulid();
    $test->sequence++;
    $when = ['occurred_at' => $at ?? now()->toIso8601ZuluString()];
    $events = [sync_event('order.created', [
        'order_id' => $orderId,
        'number' => 'C1-'.str_pad((string) $test->sequence, 4, '0', STR_PAD_LEFT),
        'sequence' => $test->sequence,
        'shift_id' => $test->shiftId,
        'kind' => $kind,
        'table_label' => $kind === 'table' ? '4' : null,
        'customer' => $kind === 'delivery' ? ['name' => 'Marta', 'phone' => '3001234567', 'address' => 'Calle 5'] : null,
        'delivery_fee' => 0,
    ], $when)];
    $total = 0;
    foreach ($lines as $i => $line) {
        [$price, $qty] = $line;
        $modifiers = $line[2] ?? [];
        $events[] = sync_event('order.item_added', [
            'order_id' => $orderId,
            'item_id' => (string) Str::ulid(),
            'batch' => 1,
            'product_id' => str_pad('P'.$i, 26, '0'),
            'name' => 'Producto '.$i,
            'unit_price' => $price,
            'quantity' => $qty,
            'modifiers' => $modifiers,
            'note' => null,
            'station_id' => null,
        ], $when);
        $total += ($price + array_sum(array_column($modifiers, 'price'))) * $qty;
    }
    $events[] = sync_event('order.paid', [
        'order_id' => $orderId,
        'shift_id' => $test->shiftId,
        'total' => $total,
        'payments' => array_map(fn (string $m, int $a): array => ['method' => $m, 'amount' => $a], array_keys($payments), $payments),
        'cash_tendered' => $payments['cash'] ?? 0,
        'change' => 0,
    ], $when);

    return $events;
}

function report_open(object $test, ?string $at = null): void
{
    push_events($test->token, [sync_event('shift.opened', ['shift_id' => $test->shiftId, 'opening_cash' => 100000], [
        'staff_id' => $test->cashier->id,
        'occurred_at' => $at ?? now()->toIso8601ZuluString(),
    ])])->assertJsonPath('results.0.status', 'accepted');
}

function report_today(?string $register = null): SalesReport
{
    return SalesReport::for(new ReportRange('2026-12-11', '2026-12-11', 'America/Bogota', $register));
}

it('coincide con el cierre de caja (CA-007-01)', function (): void {
    Notification::fake();
    report_open($this);
    push_events($this->token, [
        ...report_order($this, [[500000, 1]], ['cash' => 500000]),
        ...report_order($this, [[250000, 2]], ['transfer' => 300000, 'cash' => 200000], 'table'),
        ...report_order($this, [[250000, 1]], ['card' => 250000], 'delivery'),
        sync_event('shift.closed', ['shift_id' => $this->shiftId, 'counted' => ['cash' => 790000, 'transfer' => 300000, 'card' => 250000]], ['staff_id' => $this->cashier->id]),
    ])->assertOk()->assertJsonMissing(['status' => 'rejected']);

    $report = report_today();
    $ledger = ShiftLedger::for(Shift::query()->findOrFail($this->shiftId));

    expect($report->total)->toBe(1250000)
        ->and($report->total)->toBe($ledger->totalSales())
        ->and($report->count)->toBe(3)
        ->and($report->average())->toBe(416666)
        ->and($report->byMethod)->toBe(['cash' => 700000, 'transfer' => 300000, 'card' => 250000, 'breb' => 0])
        ->and(array_filter($report->byMethod))->toEqualCanonicalizing($ledger->sales)
        ->and($report->byKind)->toBe(['table' => 500000, 'counter' => 500000, 'takeout' => 0, 'delivery' => 250000])
        ->and($report->byHour[18])->toBe(1250000)
        ->and($report->closings)->toHaveCount(1)
        ->and($report->closings[0])->toMatchArray([
            'register' => 'Caja 1',
            'closer' => 'Ana',
            'expected' => 1350000,
            'counted' => 1340000,
            'difference' => -10000,
        ])
        ->and($report->orders[0])->toMatchArray(['number' => 'C1-0001', 'register' => 'Caja 1', 'kind' => 'Mostrador', 'cash' => 500000]);

    Notification::assertSentTo($this->owner, ShiftClosedSummary::class, function (ShiftClosedSummary $summary): bool {
        $mail = $summary->toMail($this->owner);
        $text = implode("\n", [...$mail->introLines, ...$mail->outroLines]);

        return $mail->subject === 'Cierre de Caja 1: $ 1.250.000'
            && str_contains($text, 'Ana cerro el turno el 11/12/2026 18:00')
            && str_contains($text, 'Ventas: $ 1.250.000 en 3 pedidos.')
            && str_contains($text, 'Efectivo: esperado $ 800.000, contado $ 790.000, diferencia -$ 10.000.')
            && str_contains($text, 'Datafono: esperado $ 250.000, contado $ 250.000, cuadra.')
            && str_contains((string) $mail->actionUrl, '/panel/shifts/'.$this->shiftId);
    });
});

it('cuenta en el dia de Colombia lo cobrado a las 11:30 p. m. (CA-007-02)', function (): void {
    Carbon::setTestNow('2026-12-12 05:00:00');
    report_open($this, '2026-12-12T04:00:00Z');
    push_events($this->token, report_order($this, [[30000, 1]], ['cash' => 30000], 'counter', '2026-12-12T04:30:00Z'))->assertOk();

    $eleventh = report_today();
    $twelfth = SalesReport::for(new ReportRange('2026-12-12', '2026-12-12', 'America/Bogota'));

    expect($eleventh->total)->toBe(30000)
        ->and($eleventh->byHour[23])->toBe(30000)
        ->and($eleventh->orders[0]['date'])->toBe('2026-12-11 23:30')
        ->and($twelfth->total)->toBe(0)
        ->and($twelfth->average())->toBe(0);
});

it('suma productos y adicionales sin quitados ni anulados', function (): void {
    report_open($this);
    $queso = ['option_id' => str_repeat('Q', 26), 'name' => 'Queso', 'price' => 1500];
    $first = report_order($this, [[2500, 4, [$queso]], [4000, 1]], ['cash' => 20000]);
    $voided = report_order($this, [[2500, 10]], ['cash' => 25000]);
    $orderId = $voided[0]['payload']['order_id'];
    $removed = $first[2]['payload']['item_id'];
    // El item quitado sale antes del cobro, como en la caja.
    array_splice($first, 3, 0, [sync_event('order.item_removed', ['order_id' => $first[0]['payload']['order_id'], 'item_id' => $removed, 'was_sent' => false, 'reason' => null])]);
    $first[4]['payload']['total'] = 16000;
    $first[4]['payload']['payments'] = [['method' => 'cash', 'amount' => 16000]];

    push_events($this->token, [
        ...$first,
        ...$voided,
        sync_event('order.voided', ['order_id' => $orderId, 'was_paid' => true, 'reason' => 'Cliente se fue'], ['staff_id' => $this->boss->id]),
    ])->assertOk()->assertJsonMissing(['status' => 'rejected']);

    $report = report_today();

    expect($report->total)->toBe(16000)
        ->and($report->count)->toBe(1)
        ->and($report->products)->toBe([['name' => 'Producto 0', 'units' => 4, 'value' => 16000]])
        ->and($report->modifiers)->toBe([['name' => 'Queso', 'units' => 4, 'value' => 6000]])
        ->and(OrderItem::query()->count())->toBe(3);
});

it('ordena productos por unidades o por valor', function (): void {
    report_open($this);
    push_events($this->token, [
        ...report_order($this, [[1000, 5], [9000, 1]], ['cash' => 14000]),
    ])->assertOk();

    $report = report_today();

    expect(array_column($report->productsBy('units'), 'name'))->toBe(['Producto 0', 'Producto 1'])
        ->and(array_column($report->productsBy('value'), 'name'))->toBe(['Producto 1', 'Producto 0']);
});

it('lista el control con autor, caja, hora y motivo (RF-007-04)', function (): void {
    report_open($this);
    $order = report_order($this, [[10000, 1]], ['cash' => 10000]);
    $orderId = $order[0]['payload']['order_id'];
    array_pop($order);
    push_events($this->token, [
        ...$order,
        sync_event('order.discount_applied', ['order_id' => $orderId, 'kind' => 'percent', 'value' => 10, 'amount' => 1000, 'reason' => 'Cliente frecuente'], ['staff_id' => $this->boss->id]),
        sync_event('cash.moved', ['shift_id' => $this->shiftId, 'movement_id' => (string) Str::ulid(), 'direction' => 'out', 'amount' => 20000, 'reason' => '=Proveedor'], ['staff_id' => $this->cashier->id]),
        sync_event('cash.moved', ['shift_id' => $this->shiftId, 'movement_id' => (string) Str::ulid(), 'direction' => 'in', 'amount' => 5000, 'reason' => 'Sencillo'], ['staff_id' => $this->cashier->id]),
        sync_event('order.voided', ['order_id' => $orderId, 'was_paid' => false, 'reason' => 'Error'], ['staff_id' => $this->cashier->id]),
    ])->assertOk()->assertJsonMissing(['status' => 'rejected']);

    $control = report_today()->control;

    expect(array_column($control, 'kind'))->toBe(['Descuento', 'Movimiento de efectivo', 'Movimiento de efectivo', 'Anulacion'])
        ->and($control[0])->toMatchArray(['at' => '2026-12-11 18:00', 'register' => 'Caja 1', 'staff' => 'Don Luis', 'detail' => 'C1-0001 · $ 1.000', 'reason' => 'Cliente frecuente'])
        ->and($control[1]['detail'])->toBe('Salida $ 20.000')
        ->and($control[2]['detail'])->toBe('Entrada $ 5.000')
        ->and($control[3]['detail'])->toBe('C1-0001');
});

it('filtra por caja y avisa de cajas sin sincronizar (RF-007-06)', function (): void {
    $other = Register::factory()->for($this->merchant)->linkedWith('crt_'.str_repeat('z', 40))->create(['name' => 'Caja 2', 'last_synced_at' => now()->subHours(3)]);
    Register::factory()->for($this->merchant)->linkedWith('crt_'.str_repeat('y', 40))->create(['name' => 'Caja 3', 'last_synced_at' => null]);
    Register::factory()->for($this->merchant)->revoked()->create(['name' => 'Vieja']);
    report_open($this);
    push_events($this->token, report_order($this, [[8000, 1]], ['cash' => 8000]))->assertOk();

    expect(report_today()->unsynced)->toBe(['Caja 2 (ultima vez 11/12 15:00)', 'Caja 3 (nunca ha sincronizado)'])
        ->and(report_today($this->register->id)->unsynced)->toBe([])
        ->and(report_today($this->register->id)->total)->toBe(8000)
        ->and(report_today($other->id)->total)->toBe(0);
});

it('valida el rango de fechas', function (): void {
    $range = new ReportRange('2026-12-01', '2026-12-31', 'America/Bogota');

    expect($range->days())->toBe(31)
        ->and($range->label())->toBe('2026-12-01 a 2026-12-31')
        ->and($range->start->toIso8601ZuluString())->toBe('2026-12-01T05:00:00Z')
        ->and(ReportRange::today('America/Bogota')->label())->toBe('2026-12-11')
        ->and(fn () => new ReportRange('2026-12-31', '2026-12-01', 'America/Bogota'))->toThrow(InvalidArgumentException::class)
        ->and(fn () => new ReportRange('ayer', 'hoy', 'America/Bogota'))->toThrow(InvalidArgumentException::class);
});

it('no avisa a duenos sin correo verificado', function (): void {
    Notification::fake();
    $unverified = User::factory()->for($this->merchant)->unverified()->create();
    report_open($this);
    push_events($this->token, [sync_event('shift.closed', ['shift_id' => $this->shiftId, 'counted' => ['cash' => 100000]])])->assertOk();

    Notification::assertSentTo($this->owner, ShiftClosedSummary::class, function (ShiftClosedSummary $summary): bool {
        $text = implode("\n", $summary->toMail($this->owner)->introLines);

        return str_contains($text, '— cerro el turno') && str_contains($text, 'en 0 pedidos') && str_contains($text, 'Efectivo: esperado $ 100.000, contado $ 100.000, cuadra.');
    });
    Notification::assertNotSentTo($unverified, ShiftClosedSummary::class);
});

describe('panel', function (): void {
    beforeEach(function (): void {
        report_open($this);
        push_events($this->token, [
            ...report_order($this, [[12000, 2]], ['cash' => 24000], 'table'),
            sync_event('cash.moved', ['shift_id' => $this->shiftId, 'movement_id' => (string) Str::ulid(), 'direction' => 'out', 'amount' => 3000, 'reason' => '=1+1'], ['staff_id' => $this->cashier->id]),
            sync_event('shift.closed', ['shift_id' => $this->shiftId, 'counted' => ['cash' => 121000]], ['staff_id' => $this->cashier->id]),
        ])->assertOk();
        app(Tenant::class)->forget();
        Filament::setCurrentPanel('panel');
        $this->actingAs($this->owner);
    });

    it('el inicio muestra las ventas de hoy', function (): void {
        $this->get('/panel')->assertOk()->assertSee('Ventas')->assertSee('$ 24.000');

        Livewire::test(Dashboard::class)
            ->assertSee('Resumen · 2026-12-11')
            ->assertSee('Producto 0')
            ->assertSee('Movimiento de efectivo')
            ->assertSee('Turnos cerrados')
            ->assertDontSee('Puede que falten ventas')
            ->set('filters.from', '2026-12-10')
            ->set('filters.to', '2026-12-10')
            ->assertSee('Resumen · 2026-12-10')
            ->assertSee('Nada que revisar')
            ->set('filters.from', '2026-12-11')
            ->set('filters.to', '2026-12-09')
            ->assertSee('Resumen · 2026-12-09 a 2026-12-11')
            ->set('filters.sort', 'value')
            ->assertSee('Por valor vendido');
    });

    it('descarga los CSV (RF-007-08)', function (): void {
        $page = Livewire::test(Dashboard::class);

        $page->callAction('csv-orders')->assertFileDownloaded('pedidos-2026-12-11-2026-12-11.csv');
        $page->callAction('csv-products')->assertFileDownloaded('productos-2026-12-11-2026-12-11.csv');
        $page->callAction('csv-control')->assertFileDownloaded('control-2026-12-11-2026-12-11.csv');

        $report = report_today();
        $csv = fn (Symfony\Component\HttpFoundation\StreamedResponse $r): string => (function () use ($r): string {
            ob_start();
            $r->sendContent();

            return (string) ob_get_clean();
        })();

        expect($csv(App\Support\Reports\ReportCsv::orders($report)))->toContain("Fecha,Numero,Caja,Tipo,Total,Efectivo,Transferencia,Datafono\n\"2026-12-11 18:00\",C1-0001,\"Caja 1\",Mesa,24000,24000,0,0")
            ->and($csv(App\Support\Reports\ReportCsv::products($report)))->toContain('Producto,"Producto 0",2,24000')
            ->and($csv(App\Support\Reports\ReportCsv::control($report)))->toContain("'=1+1")
            ->and($csv(App\Support\Reports\ReportCsv::control($report)))->toContain('"Cierre de caja",,,121000,121000,0');
    });

    it('otro comercio no ve estas ventas', function (): void {
        $stranger = User::factory()->create();
        app(Tenant::class)->forget();
        $this->actingAs($stranger);

        $this->get('/panel')->assertOk()->assertDontSee('$ 24.000');
        expect(Order::query()->count())->toBe(0)
            ->and(Payment::query()->count())->toBe(0);
    });
});

it('un mes con 5.000 pedidos carga en menos de 2 segundos (RNF-007-01)', function (): void {
    report_open($this);
    $start = Carbon::parse('2026-11-12 13:00:00');
    $orders = [];
    $items = [];
    $payments = [];
    for ($i = 1; $i <= 5000; $i++) {
        $id = (string) Str::ulid();
        $at = $start->copy()->addMinutes($i * 8);
        $orders[] = [
            'id' => $id, 'merchant_id' => $this->merchant->id, 'register_id' => $this->register->id, 'shift_id' => $this->shiftId,
            'number' => 'C1-'.$i, 'sequence' => $i, 'kind' => 'counter', 'status' => 'paid', 'total' => 12000,
            'delivery_fee' => 0, 'discount' => 0, 'created_at' => $at, 'paid_at' => $at,
        ];
        foreach ([[1, 5000], [2, 3500]] as [$n, $price]) {
            $items[] = [
                'id' => (string) Str::ulid(), 'merchant_id' => $this->merchant->id, 'order_id' => $id, 'batch' => 1,
                'product_id' => str_pad('P'.$n, 26, '0'), 'name' => 'Producto '.$n, 'unit_price' => $price, 'quantity' => $n === 1 ? 1 : 2,
                'modifiers' => '[{"option_id":"01JF0000000000000000000014","name":"Aji","price":0}]', 'line_total' => $n === 1 ? 5000 : 7000,
            ];
        }
        $payments[] = [
            'id' => (string) Str::ulid(), 'merchant_id' => $this->merchant->id, 'order_id' => $id, 'shift_id' => $this->shiftId,
            'method' => PaymentMethod::cases()[$i % 3]->value, 'amount' => 12000, 'paid_at' => $at,
        ];
    }
    foreach (array_chunk($orders, 250) as $chunk) {
        Order::query()->insert($chunk);
    }
    foreach (array_chunk($items, 250) as $chunk) {
        OrderItem::query()->insert($chunk);
    }
    foreach (array_chunk($payments, 250) as $chunk) {
        Payment::query()->insert($chunk);
    }

    $started = hrtime(true);
    $report = SalesReport::for(new ReportRange('2026-11-12', '2026-12-11', 'America/Bogota'));
    $seconds = (hrtime(true) - $started) / 1e9;

    expect($report->count)->toBe(5000)
        ->and($report->total)->toBe(60000000)
        ->and(array_sum($report->byMethod))->toBe(60000000)
        ->and($report->modifiers[0])->toBe(['name' => 'Aji', 'units' => 15000, 'value' => 0])
        ->and($seconds)->toBeLessThan(2.0);
});
