<?php

declare(strict_types=1);

use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Enums\StaffRole;
use App\Filament\Resources\Orders\Pages\ListOrders;
use App\Filament\Resources\Orders\Pages\ViewOrder;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Register;
use App\Models\Shift;
use App\Models\StaffMember;
use App\Models\User;
use App\Policies\OrderPolicy;
use App\Support\Shifts\ShiftLedger;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Livewire\Livewire;

/*
| Pedidos y cobros en la nube (spec 003).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 18:00:00');
    $this->token = 'crt_'.str_repeat('o', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
    $this->cashier = StaffMember::factory()->for($this->merchant)->create(['name' => 'Ana']);
    $this->owner = StaffMember::factory()->for($this->merchant)->create(['role' => StaffRole::Owner]);
    $this->shiftId = (string) Str::ulid();
    push_events($this->token, [sync_event('shift.opened', ['shift_id' => $this->shiftId, 'opening_cash' => 50000], ['staff_id' => $this->cashier->id])])
        ->assertJsonPath('results.0.status', 'accepted');
});

function created(string $orderId, int $sequence, string $shiftId, array $overrides = []): array
{
    return sync_event('order.created', array_merge([
        'order_id' => $orderId,
        'number' => 'C1-'.str_pad((string) $sequence, 4, '0', STR_PAD_LEFT),
        'sequence' => $sequence,
        'shift_id' => $shiftId,
        'kind' => 'table',
        'table_label' => '4',
        'customer' => null,
        'delivery_fee' => 0,
    ], $overrides));
}

function added(string $orderId, string $itemId, int $price, int $qty, array $modifiers = []): array
{
    return sync_event('order.item_added', [
        'order_id' => $orderId,
        'item_id' => $itemId,
        'batch' => 1,
        'product_id' => '01JF0000000000000000000012',
        'name' => 'Empanada',
        'unit_price' => $price,
        'quantity' => $qty,
        'modifiers' => $modifiers,
        'note' => 'Doradas',
        'station_id' => null,
    ]);
}

function paid(string $orderId, string $shiftId, int $total, array $payments): array
{
    return sync_event('order.paid', [
        'order_id' => $orderId,
        'shift_id' => $shiftId,
        'total' => $total,
        'payments' => $payments,
        'cash_tendered' => 50000,
        'change' => 0,
    ]);
}

it('arma, cobra mixto y cuadra el turno (CA-003-02, CA-006-01)', function (): void {
    $order = (string) Str::ulid();
    $item = (string) Str::ulid();
    $removed = (string) Str::ulid();

    push_events($this->token, [
        created($order, 1, $this->shiftId),
        added($order, $item, 2500, 4, [['option_id' => '01JF0000000000000000000014', 'name' => 'Queso', 'price' => 1500]]),
        added($order, $removed, 4000, 1),
        sync_event('order.sent', ['order_id' => $order, 'batch' => 1, 'item_ids' => [$item, $removed]]),
        sync_event('order.item_removed', ['order_id' => $order, 'item_id' => $removed, 'was_sent' => true, 'reason' => 'Se cayo']),
        added($order, (string) Str::ulid(), 22000, 1),
        sync_event('order.discount_applied', ['order_id' => $order, 'kind' => 'amount', 'value' => 100, 'amount' => 0, 'reason' => 'x'], ['staff_id' => $this->owner->id]),
        paid($order, $this->shiftId, 38000, [['method' => 'cash', 'amount' => 18000], ['method' => 'transfer', 'amount' => 20000]]),
    ])->assertOk()->assertJsonMissing(['status' => 'rejected']);

    $model = Order::query()->findOrFail($order);
    $shift = Shift::query()->findOrFail($this->shiftId);
    $ledger = ShiftLedger::for($shift);

    expect($model->status)->toBe(OrderStatus::Paid)
        ->and($model->total)->toBe(38000)
        ->and($model->subtotal())->toBe(38000)
        ->and($model->title())->toBe('Mesa 4')
        ->and(OrderItem::query()->findOrFail($item)->line_total)->toBe(16000)
        ->and(OrderItem::query()->findOrFail($removed)->removed_reason)->toBe('Se cayo')
        ->and(OrderItem::query()->findOrFail($item)->sent_at)->not->toBeNull()
        ->and($ledger->expected(PaymentMethod::Cash))->toBe(68000)
        ->and($ledger->expected(PaymentMethod::Transfer))->toBe(20000)
        ->and($ledger->totalSales())->toBe(38000);
});

it('anular un cobrado lo saca del cuadre, solo el dueno (CA-006-02)', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [
        created($order, 1, $this->shiftId, ['kind' => 'counter', 'table_label' => null]),
        added($order, (string) Str::ulid(), 25000, 1),
        paid($order, $this->shiftId, 25000, [['method' => 'cash', 'amount' => 25000]]),
    ]);
    $shift = Shift::query()->findOrFail($this->shiftId);
    expect(ShiftLedger::for($shift)->expected(PaymentMethod::Cash))->toBe(75000);

    $void = fn (?string $staff): array => sync_event('order.voided', ['order_id' => $order, 'was_paid' => true, 'reason' => 'cliente se fue'], ['staff_id' => $staff]);

    push_events($this->token, [$void($this->cashier->id), $void(null)])
        ->assertJsonPath('results.0.error', 'not_allowed')
        ->assertJsonPath('results.1.error', 'not_allowed');
    push_events($this->token, [$void($this->owner->id)])->assertJsonPath('results.0.status', 'accepted');
    push_events($this->token, [$void($this->owner->id)])->assertJsonPath('results.0.error', 'order_not_open');

    $model = Order::query()->findOrFail($order);
    expect($model->status)->toBe(OrderStatus::Voided)
        ->and($model->void_reason)->toBe('cliente se fue')
        ->and($model->payments()->count())->toBe(1)
        ->and(ShiftLedger::for($shift)->expected(PaymentMethod::Cash))->toBe(50000);
});

it('el cajero anula un pedido abierto', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [
        created($order, 1, $this->shiftId),
        sync_event('order.voided', ['order_id' => $order, 'was_paid' => false, 'reason' => 'Repetido'], ['staff_id' => $this->cashier->id]),
    ])->assertJsonPath('results.1.status', 'accepted');

    push_events($this->token, [added($order, (string) Str::ulid(), 1000, 1)])->assertJsonPath('results.0.error', 'order_not_open');
});

it('el descuento lo aplica solo el dueno', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [created($order, 1, $this->shiftId)]);

    push_events($this->token, [sync_event('order.discount_applied', ['order_id' => $order, 'kind' => 'percent', 'value' => 10, 'amount' => 500, 'reason' => 'x'], ['staff_id' => $this->cashier->id])])
        ->assertJsonPath('results.0.error', 'not_allowed');
});

it('guarda el domicilio con sus datos', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [created($order, 1, $this->shiftId, [
        'kind' => 'delivery',
        'table_label' => null,
        'customer' => ['name' => 'Luz', 'phone' => '3001112233', 'address' => 'Cra 1'],
        'delivery_fee' => 3000,
    ])])->assertJsonPath('results.0.status', 'accepted');

    $model = Order::query()->findOrFail($order);
    expect($model->title())->toBe('Domicilio Luz')
        ->and($model->customer_address)->toBe('Cra 1')
        ->and($model->delivery_fee)->toBe(3000);
});

it('pasa un pedido al siguiente turno y el nuevo lo adopta (RF-006-08)', function (): void {
    $order = (string) Str::ulid();
    $next = (string) Str::ulid();
    push_events($this->token, [
        created($order, 1, $this->shiftId),
        sync_event('order.carried_over', ['order_id' => $order, 'from_shift_id' => $this->shiftId]),
        sync_event('shift.closed', ['shift_id' => $this->shiftId, 'counted' => ['cash' => 50000]]),
        sync_event('shift.opened', ['shift_id' => $next, 'opening_cash' => 0]),
    ])->assertJsonMissing(['status' => 'rejected']);

    expect(Order::query()->findOrFail($order)->shift_id)->toBe($next);
});

it('el mesero pide la cuenta, cambia de mesa y otro item la quita (RF-012-05, RF-012-07)', function (): void {
    $waiter = StaffMember::factory()->for($this->merchant)->create(['role' => StaffRole::Waiter, 'name' => 'Luis']);
    $order = (string) Str::ulid();
    $counter = (string) Str::ulid();

    push_events($this->token, [
        created($order, 1, $this->shiftId),
        added($order, (string) Str::ulid(), 2500, 1),
        sync_event('order.bill_requested', ['order_id' => $order], ['staff_id' => $waiter->id]),
        sync_event('order.table_changed', ['order_id' => $order, 'from' => '4', 'to' => '7'], ['staff_id' => $waiter->id]),
    ])->assertJsonMissing(['status' => 'rejected']);

    $model = Order::query()->findOrFail($order);
    expect($model->bill_requested_at?->toDateTimeString())->toBe('2026-12-11 18:00:00')
        ->and($model->table_label)->toBe('7')
        ->and(StaffRole::Waiter->label())->toBe('Mesero');

    push_events($this->token, [added($order, (string) Str::ulid(), 1000, 1)])->assertJsonMissing(['status' => 'rejected']);
    expect(Order::query()->findOrFail($order)->bill_requested_at)->toBeNull();

    push_events($this->token, [
        created($counter, 2, $this->shiftId, ['kind' => 'counter', 'table_label' => null]),
        sync_event('order.table_changed', ['order_id' => $counter, 'from' => '1', 'to' => '2']),
        sync_event('order.bill_requested', ['order_id' => (string) Str::ulid()]),
    ])
        ->assertJsonPath('results.1.error', 'not_a_table')
        ->assertJsonPath('results.2.error', 'unknown_order');
});

it('rechaza lo que no cuadra', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [created($order, 1, $this->shiftId)]);

    push_events($this->token, [
        created($order, 2, $this->shiftId),
        created((string) Str::ulid(), 1, $this->shiftId),
        created((string) Str::ulid(), 3, (string) Str::ulid()),
        added((string) Str::ulid(), (string) Str::ulid(), 1000, 1),
        sync_event('order.item_removed', ['order_id' => $order, 'item_id' => (string) Str::ulid(), 'was_sent' => false, 'reason' => null]),
        paid($order, $this->shiftId, 5000, [['method' => 'cash', 'amount' => 4000]]),
        paid($order, (string) Str::ulid(), 0, []),
        created((string) Str::ulid(), 4, $this->shiftId, ['table_label' => null]),
        sync_event('order.item_removed', ['order_id' => $order, 'item_id' => (string) Str::ulid(), 'was_sent' => true, 'reason' => null]),
    ])
        ->assertJsonPath('results.0.error', 'order_exists')
        ->assertJsonPath('results.1.error', 'sequence_taken')
        ->assertJsonPath('results.2.error', 'unknown_shift')
        ->assertJsonPath('results.3.error', 'unknown_order')
        ->assertJsonPath('results.4.error', 'unknown_item')
        ->assertJsonPath('results.5.error', 'payment_mismatch')
        ->assertJsonPath('results.6.error', 'unknown_shift')
        ->assertJsonPath('results.7.error', 'invalid_payload: table_label')
        ->assertJsonPath('results.8.error', 'invalid_payload: reason');

    $item = (string) Str::ulid();
    push_events($this->token, [added($order, $item, 1000, 1), added($order, $item, 1000, 1)])
        ->assertJsonPath('results.1.error', 'item_exists');
});

it('otra caja no puede tocar mis pedidos', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [created($order, 1, $this->shiftId)]);
    $otherToken = 'crt_'.str_repeat('x', 40);
    Register::factory()->for($this->merchant)->linkedWith($otherToken)->create();

    push_events($otherToken, [added($order, (string) Str::ulid(), 1000, 1)])->assertJsonPath('results.0.error', 'unknown_order');
});

it('el panel muestra los pedidos del comercio con su detalle', function (): void {
    $order = (string) Str::ulid();
    push_events($this->token, [
        created($order, 1, $this->shiftId, [
            'kind' => 'delivery',
            'table_label' => null,
            'customer' => ['name' => 'Luz', 'phone' => '3001112233', 'address' => 'Cra 1'],
            'delivery_fee' => 3000,
        ]),
        added($order, (string) Str::ulid(), 2500, 2, [['option_id' => '01JF0000000000000000000014', 'name' => 'Aji', 'price' => 0]]),
        sync_event('order.discount_applied', ['order_id' => $order, 'kind' => 'amount', 'value' => 1000, 'amount' => 1000, 'reason' => 'Amiga'], ['staff_id' => $this->owner->id]),
        paid($order, $this->shiftId, 7000, [['method' => 'card', 'amount' => 7000]]),
    ]);
    $foreignToken = 'crt_'.str_repeat('y', 40);
    $foreignRegister = Register::factory()->linkedWith($foreignToken)->create();
    $foreignShift = (string) Str::ulid();
    $foreignOrder = (string) Str::ulid();
    push_events($foreignToken, [
        sync_event('shift.opened', ['shift_id' => $foreignShift, 'opening_cash' => 0]),
        created($foreignOrder, 1, $foreignShift),
    ]);

    app(Tenant::class)->forget();
    Filament::setCurrentPanel('panel');
    $user = User::factory()->create(['merchant_id' => $this->merchant->id]);
    $this->actingAs($user);

    Livewire::test(ListOrders::class)
        ->assertCountTableRecords(1)
        ->assertSee('Domicilio Luz')
        ->assertSee('Cobrado')
        ->assertSee('$ 7.000');

    Livewire::test(ViewOrder::class, ['record' => $order])
        ->assertOk()
        ->assertSee('2 x Empanada')
        ->assertSee('Aji · Doradas')
        ->assertSee('Datafono')
        ->assertSee('Amiga')
        ->assertSee('Cra 1');

    Livewire::test(ViewOrder::class, ['record' => $foreignOrder])->assertNotFound();

    $model = Order::query()->findOrFail($order);
    expect((new OrderPolicy)->view($user, $model))->toBeTrue()
        ->and((new OrderPolicy)->create($user))->toBeFalse()
        ->and((new OrderPolicy)->update($user, $model))->toBeFalse()
        ->and((new OrderPolicy)->delete($user, $model))->toBeFalse()
        ->and($model->creator)->toBeNull()
        ->and($model->register->id)->toBe($this->register->id)
        ->and($foreignRegister->id)->not->toBe($this->register->id);
});
