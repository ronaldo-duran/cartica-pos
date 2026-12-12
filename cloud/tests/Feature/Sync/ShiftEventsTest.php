<?php

declare(strict_types=1);

use App\Enums\PaymentMethod;
use App\Filament\Resources\Shifts\Pages\ListShifts;
use App\Filament\Resources\Shifts\Pages\ViewShift;
use App\Filament\Resources\Shifts\ShiftResource;
use App\Models\CashMovement;
use App\Models\Register;
use App\Models\Shift;
use App\Models\StaffMember;
use App\Models\User;
use App\Policies\ShiftPolicy;
use App\Support\Shifts\ShiftLedger;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Livewire\Livewire;

/*
| Turnos y efectivo en la nube (spec 006).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 13:00:00');
    $this->token = 'crt_'.str_repeat('s', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
    $this->staff = StaffMember::factory()->for($this->merchant)->create(['name' => 'Ana']);
    $this->shiftId = (string) Str::ulid();
});

function openShift(string $token, string $shiftId, string $staffId, int $base = 50000): Illuminate\Testing\TestResponse
{
    return push_events($token, [sync_event('shift.opened', ['shift_id' => $shiftId, 'opening_cash' => $base], ['staff_id' => $staffId])]);
}

function moveCash(string $shiftId, string $direction, int $amount, string $reason = 'Proveedor'): array
{
    return sync_event('cash.moved', [
        'shift_id' => $shiftId,
        'movement_id' => (string) Str::ulid(),
        'direction' => $direction,
        'amount' => $amount,
        'reason' => $reason,
    ]);
}

function closeShift(string $shiftId, array $counted): array
{
    return sync_event('shift.closed', ['shift_id' => $shiftId, 'counted' => $counted, 'expected' => ['cash' => 0]]);
}

it('abre, mueve efectivo y cierra con cuadre calculado desde los hechos', function (): void {
    openShift($this->token, $this->shiftId, $this->staff->id)->assertJsonPath('results.0.status', 'accepted');

    push_events($this->token, [
        moveCash($this->shiftId, 'out', 10000),
        moveCash($this->shiftId, 'in', 3000, 'Sencillo'),
        closeShift($this->shiftId, ['cash' => 42000, 'transfer' => 0]),
    ])->assertJsonPath('results.2.status', 'accepted');

    $shift = Shift::query()->findOrFail($this->shiftId);
    $ledger = ShiftLedger::for($shift);

    expect($shift->opened_by)->toBe($this->staff->id)
        ->and($shift->opening_cash)->toBe(50000)
        ->and($shift->closed_at)->not->toBeNull()
        ->and($shift->counted)->toBe(['cash' => 42000, 'transfer' => 0, 'card' => 0, 'breb' => 0])
        ->and($ledger->expected(PaymentMethod::Cash))->toBe(43000)
        ->and($ledger->difference($shift, PaymentMethod::Cash))->toBe(-1000)
        ->and($ledger->expected(PaymentMethod::Transfer))->toBe(0)
        ->and($ledger->totalSales())->toBe(0)
        ->and(CashMovement::query()->count())->toBe(2);
});

it('rechaza un turno repetido o un segundo turno abierto', function (): void {
    openShift($this->token, $this->shiftId, $this->staff->id);

    $again = sync_event('shift.opened', ['shift_id' => $this->shiftId, 'opening_cash' => 0]);
    $second = sync_event('shift.opened', ['shift_id' => (string) Str::ulid(), 'opening_cash' => 0]);

    push_events($this->token, [$again, $second])
        ->assertJsonPath('results.0.error', 'shift_exists')
        ->assertJsonPath('results.1.error', 'shift_already_open');
});

it('rechaza movimientos y cierres sobre turnos ajenos, cerrados o inexistentes', function (): void {
    $otherToken = 'crt_'.str_repeat('t', 40);
    Register::factory()->for($this->merchant)->linkedWith($otherToken)->create();
    openShift($this->token, $this->shiftId, $this->staff->id);

    push_events($otherToken, [moveCash($this->shiftId, 'out', 100)])->assertJsonPath('results.0.error', 'unknown_shift');
    push_events($this->token, [moveCash((string) Str::ulid(), 'out', 100)])->assertJsonPath('results.0.error', 'unknown_shift');

    push_events($this->token, [closeShift($this->shiftId, ['cash' => 50000])]);
    push_events($this->token, [moveCash($this->shiftId, 'out', 100), closeShift($this->shiftId, ['cash' => 1])])
        ->assertJsonPath('results.0.error', 'shift_closed')
        ->assertJsonPath('results.1.error', 'shift_closed');
});

it('valida los datos de cada evento de turno', function (string $type, array $payload, string $field): void {
    push_events($this->token, [sync_event($type, $payload)])
        ->assertJsonPath('results.0.status', 'rejected')
        ->assertJsonPath('results.0.error', fn (string $error): bool => str_contains($error, $field));
})->with([
    'base negativa' => ['shift.opened', ['shift_id' => '01M9H5X0000000000000000001', 'opening_cash' => -1], 'opening_cash'],
    'direccion rara' => ['cash.moved', ['shift_id' => '01M9H5X0000000000000000001', 'movement_id' => '01M9H5X0000000000000000002', 'direction' => 'sideways', 'amount' => 1, 'reason' => 'x'], 'direction'],
    'valor cero' => ['cash.moved', ['shift_id' => '01M9H5X0000000000000000001', 'movement_id' => '01M9H5X0000000000000000002', 'direction' => 'in', 'amount' => 0, 'reason' => 'x'], 'amount'],
    'contado negativo' => ['shift.closed', ['shift_id' => '01M9H5X0000000000000000001', 'counted' => ['cash' => -5]], 'counted.cash'],
]);

it('muestra los turnos y el cuadre en el panel', function (): void {
    openShift($this->token, $this->shiftId, $this->staff->id);
    push_events($this->token, [moveCash($this->shiftId, 'out', 10000, 'Hielo'), closeShift($this->shiftId, ['cash' => 39000])]);
    $foreign = Register::factory()->linkedWith('crt_'.str_repeat('f', 40))->create();
    $foreignShift = (string) Str::ulid();
    openShift('crt_'.str_repeat('f', 40), $foreignShift, StaffMember::factory()->for($foreign->merchant)->create()->id);

    app(Tenant::class)->forget();
    Filament::setCurrentPanel('panel');
    $owner = User::factory()->create(['merchant_id' => $this->merchant->id]);
    $this->actingAs($owner);

    Livewire::test(ListShifts::class)
        ->assertCanSeeTableRecords([Shift::query()->findOrFail($this->shiftId)])
        ->assertCountTableRecords(1)
        ->assertSee('-$ 1.000');

    Livewire::test(ViewShift::class, ['record' => $this->shiftId])
        ->assertOk()
        ->assertSee('Esperado')
        ->assertSee('$ 40.000')
        ->assertSee('$ 39.000')
        ->assertSee('Hielo')
        ->assertSee('Ana');

    Livewire::test(ViewShift::class, ['record' => $foreignShift])->assertNotFound();

    $shift = Shift::query()->findOrFail($this->shiftId);
    expect((new ShiftPolicy)->view($owner, $shift))->toBeTrue()
        ->and((new ShiftPolicy)->create($owner))->toBeFalse()
        ->and((new ShiftPolicy)->update($owner, $shift))->toBeFalse()
        ->and((new ShiftPolicy)->delete($owner, $shift))->toBeFalse()
        ->and(ShiftResource::money(null))->toBe('—');
});

it('un turno abierto no muestra diferencia', function (): void {
    openShift($this->token, $this->shiftId, $this->staff->id);
    $shift = Shift::query()->findOrFail($this->shiftId);

    expect(ShiftLedger::for($shift)->difference($shift, PaymentMethod::Cash))->toBeNull()
        ->and($shift->opener?->name)->toBe('Ana')
        ->and($shift->register->id)->toBe($this->register->id);
});
