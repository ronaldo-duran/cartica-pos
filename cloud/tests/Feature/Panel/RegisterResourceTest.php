<?php

declare(strict_types=1);

use App\Filament\Resources\Registers\Pages\CreateRegister;
use App\Filament\Resources\Registers\Pages\ListRegisters;
use App\Models\Register;
use App\Models\RegisterLinkCode;
use App\Models\User;
use Filament\Facades\Filament;
use Livewire\Livewire;

/*
| Cajas (HU-001-04, HU-001-06, RF-001-07, RF-001-08, RF-001-12).
*/

beforeEach(function (): void {
    Filament::setCurrentPanel('panel');
    $this->owner = User::factory()->create();
    $this->actingAs($this->owner);
});

it('crea una caja con prefijo en mayusculas', function (): void {
    Livewire::test(CreateRegister::class)
        ->fillForm(['name' => 'Barra', 'prefix' => 'bar'])
        ->call('create')
        ->assertHasNoFormErrors();

    $register = Register::query()->where('name', 'Barra')->firstOrFail();
    expect($register->prefix)->toBe('BAR')->and($register->merchant_id)->toBe($this->owner->merchant_id);
});

it('no repite el prefijo en el comercio, pero si entre comercios', function (): void {
    Register::factory()->for($this->owner->merchant)->create(['prefix' => 'C1']);
    Register::factory()->create(['prefix' => 'C2']);

    Livewire::test(CreateRegister::class)
        ->fillForm(['name' => 'Otra', 'prefix' => 'C1'])
        ->call('create')
        ->assertHasFormErrors(['prefix']);

    Livewire::test(CreateRegister::class)
        ->fillForm(['name' => 'Otra', 'prefix' => 'C2'])
        ->call('create')
        ->assertHasNoFormErrors();
});

it('rechaza prefijos de mas de 3 o con simbolos', function (string $prefix): void {
    Livewire::test(CreateRegister::class)
        ->fillForm(['name' => 'Otra', 'prefix' => $prefix])
        ->call('create')
        ->assertHasFormErrors(['prefix']);
})->with(['C', 'CAJA', 'C-1']);

it('genera el codigo de vinculacion y lo muestra una vez', function (): void {
    $register = Register::factory()->for($this->owner->merchant)->create();

    Livewire::test(ListRegisters::class)
        ->callAction(\Filament\Actions\Testing\TestAction::make('linkCode')->table($register))
        ->assertNotified();

    $code = RegisterLinkCode::query()->where('register_id', $register->id)->firstOrFail();
    expect($code->expires_at->diffInMinutes(now(), true))->toBeGreaterThan(14)->toBeLessThanOrEqual(15);
});

it('revoca una caja vinculada', function (): void {
    $register = Register::factory()->for($this->owner->merchant)->linkedWith('crt_'.str_repeat('e', 40))->create();

    Livewire::test(ListRegisters::class)
        ->callAction(\Filament\Actions\Testing\TestAction::make('revoke')->table($register))
        ->assertNotified();

    expect($register->refresh()->revoked_at)->not->toBeNull();
    $this->withToken('crt_'.str_repeat('e', 40))->getJson('/api/v1/ping')->assertJson(['error' => 'register_revoked']);
});

it('no ofrece revocar una caja sin vincular', function (): void {
    $register = Register::factory()->for($this->owner->merchant)->create();

    Livewire::test(ListRegisters::class)
        ->assertActionHidden(\Filament\Actions\Testing\TestAction::make('revoke')->table($register));
});
