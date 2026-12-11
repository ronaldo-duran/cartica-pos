<?php

declare(strict_types=1);

use App\Filament\Resources\RegisterEvents\Pages\ListRegisterEvents;
use App\Filament\Resources\RegisterEvents\RegisterEventResource;
use App\Filament\Resources\Registers\Pages\ListRegisters;
use App\Filament\Resources\Registers\RegisterResource;
use App\Filament\Resources\RejectedEvents\Pages\ListRejectedEvents;
use App\Filament\Resources\RejectedEvents\RejectedEventResource;
use App\Models\Register;
use App\Models\RegisterEvent;
use App\Models\RejectedEvent;
use App\Models\User;
use App\Policies\RegisterEventPolicy;
use App\Policies\RejectedEventPolicy;
use Filament\Facades\Filament;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Livewire\Livewire;

/*
| Lo que el dueno ve de la sincronizacion (RF-004-06, RF-004-08).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 15:30:00');
    Filament::setCurrentPanel('panel');
    $this->owner = User::factory()->create();
    $this->merchant = $this->owner->merchant;
    $this->actingAs($this->owner);
});

function eventFor(Register $register, bool $needsReview = false): RegisterEvent
{
    return RegisterEvent::query()->create([
        'id' => (string) Str::ulid(),
        'merchant_id' => $register->merchant_id,
        'register_id' => $register->id,
        'type' => 'product.availability_changed',
        'schema_version' => 1,
        'occurred_at' => now(),
        'received_at' => now(),
        'needs_review' => $needsReview,
        'payload' => ['product_id' => 'x', 'is_sold_out' => true],
    ]);
}

function rejectedFor(Register $register): RejectedEvent
{
    return RejectedEvent::query()->create([
        'merchant_id' => $register->merchant_id,
        'register_id' => $register->id,
        'event_id' => (string) Str::ulid(),
        'type' => 'order.teleported',
        'error' => 'unknown_type',
        'raw' => ['type' => 'order.teleported'],
    ]);
}

it('muestra la actividad de sus cajas y no la de otros', function (): void {
    $mine = eventFor(Register::factory()->for($this->merchant)->create(), needsReview: true);
    $foreign = eventFor(Register::factory()->create());

    Livewire::test(ListRegisterEvents::class)
        ->assertCanSeeTableRecords([$mine])
        ->assertCanNotSeeTableRecords([$foreign])
        ->assertSee('Agotado cambiado')
        ->filterTable('needs_review', true)
        ->assertCanSeeTableRecords([$mine]);
});

it('muestra los rechazados con contador en el menu (CA-004-03)', function (): void {
    $mine = rejectedFor(Register::factory()->for($this->merchant)->create());
    $foreign = rejectedFor(Register::factory()->create());

    Livewire::test(ListRejectedEvents::class)
        ->assertCanSeeTableRecords([$mine])
        ->assertCanNotSeeTableRecords([$foreign])
        ->assertSee('unknown_type');

    expect(RejectedEventResource::getNavigationBadge())->toBe('1')
        ->and(RejectedEventResource::getNavigationBadgeColor())->toBe('danger');
});

it('no muestra contador sin rechazados', function (): void {
    expect(RejectedEventResource::getNavigationBadge())->toBeNull();
});

it('senala las cajas que llevan mas de un dia sin sincronizar (RF-004-08)', function (): void {
    $stale = Register::factory()->for($this->merchant)->linkedWith('crt_'.str_repeat('a', 40))->create(['name' => 'Vieja']);
    $stale->forceFill(['last_synced_at' => now()->subHours(25)])->saveQuietly();
    $neverSynced = Register::factory()->for($this->merchant)->linkedWith('crt_'.str_repeat('b', 40))->create();
    $neverSynced->forceFill(['linked_at' => now()->subDays(2)])->saveQuietly();
    $fresh = Register::factory()->for($this->merchant)->linkedWith('crt_'.str_repeat('c', 40))->create();
    $fresh->forceFill(['last_synced_at' => now()->subHour()])->saveQuietly();
    Register::factory()->for($this->merchant)->create();
    $revoked = Register::factory()->for($this->merchant)->linkedWith('crt_'.str_repeat('d', 40))->revoked()->create();
    $revoked->forceFill(['last_synced_at' => now()->subDays(5)])->saveQuietly();

    expect(Register::query()->stale()->pluck('id')->sort()->values()->all())
        ->toBe(collect([$stale->id, $neverSynced->id])->sort()->values()->all())
        ->and($stale->fresh()?->isStale())->toBeTrue()
        ->and($fresh->fresh()?->isStale())->toBeFalse()
        ->and($revoked->fresh()?->isStale())->toBeFalse()
        ->and(RegisterResource::getNavigationBadge())->toBe('2')
        ->and(RegisterResource::getNavigationBadgeTooltip())->toContain('un dia');

    Livewire::test(ListRegisters::class)->assertSee('Ultima sincronizacion');
});

it('no muestra contador de cajas si todas estan al dia', function (): void {
    expect(RegisterResource::getNavigationBadge())->toBeNull();
});

it('los eventos son de solo lectura en el panel', function (): void {
    $event = eventFor(Register::factory()->for($this->merchant)->create());
    $rejected = rejectedFor(Register::factory()->for($this->merchant)->create());
    $foreign = eventFor(Register::factory()->create());

    expect((new RegisterEventPolicy)->create($this->owner))->toBeFalse()
        ->and((new RegisterEventPolicy)->update($this->owner, $event))->toBeFalse()
        ->and((new RegisterEventPolicy)->delete($this->owner, $event))->toBeFalse()
        ->and((new RegisterEventPolicy)->view($this->owner, $event))->toBeTrue()
        ->and((new RegisterEventPolicy)->view($this->owner, $foreign))->toBeFalse()
        ->and((new RejectedEventPolicy)->create($this->owner))->toBeFalse()
        ->and((new RejectedEventPolicy)->update($this->owner, $rejected))->toBeFalse()
        ->and((new RejectedEventPolicy)->delete($this->owner, $rejected))->toBeFalse()
        ->and((new RejectedEventPolicy)->view($this->owner, $rejected))->toBeTrue()
        ->and(RegisterEventResource::canCreate())->toBeFalse();
});

it('muestra las horas en la zona del comercio', function (): void {
    eventFor(Register::factory()->for($this->merchant)->create());

    Livewire::test(ListRegisterEvents::class)->assertSee('11/12/2026 10:30:00');
});
