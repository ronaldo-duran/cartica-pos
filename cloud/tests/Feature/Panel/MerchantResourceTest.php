<?php

declare(strict_types=1);

use App\Filament\Resources\Merchants\MerchantResource;
use App\Filament\Resources\Merchants\Pages\EditMerchant;
use App\Models\User;
use Filament\Facades\Filament;
use Livewire\Livewire;
use OwenIt\Auditing\Models\Audit;

/*
| Datos del comercio y auditoria (RF-001-04, RF-001-13).
*/

beforeEach(function (): void {
    Filament::setCurrentPanel('panel');
    $this->owner = User::factory()->create();
    $this->actingAs($this->owner);
});

it('edita los datos del propio comercio y lo audita', function (): void {
    Livewire::test(EditMerchant::class, ['record' => $this->owner->merchant_id])
        ->fillForm(['name' => 'Nuevo nombre', 'tax_id' => '900123456-7', 'address' => 'Calle 1 # 2-3'])
        ->call('save')
        ->assertHasNoFormErrors();

    $merchant = $this->owner->merchant()->firstOrFail();
    expect($merchant->name)->toBe('Nuevo nombre')->and($merchant->tax_id)->toBe('900123456-7');

    $audit = Audit::query()->where('auditable_id', $merchant->id)->where('event', 'updated')->firstOrFail();
    expect($audit->user_id)->toBe($this->owner->id)
        ->and($audit->new_values)->toHaveKey('name', 'Nuevo nombre');
});

it('lleva el menu al comercio propio', function (): void {
    expect(MerchantResource::getNavigationUrl())->toContain($this->owner->merchant_id);
});
