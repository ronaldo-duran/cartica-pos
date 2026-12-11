<?php

declare(strict_types=1);

use App\Enums\StaffRole;
use App\Filament\Resources\StaffMembers\Pages\CreateStaffMember;
use App\Filament\Resources\StaffMembers\Pages\EditStaffMember;
use App\Filament\Resources\StaffMembers\Pages\ListStaffMembers;
use App\Models\StaffMember;
use App\Models\User;
use Filament\Facades\Filament;
use Livewire\Livewire;

/*
| Personas de la caja (HU-001-03, RF-001-05, RF-001-06, RF-001-12).
*/

beforeEach(function (): void {
    Filament::setCurrentPanel('panel');
    $this->owner = User::factory()->create();
    $this->actingAs($this->owner);
});

it('crea una persona con PIN cifrado', function (): void {
    Livewire::test(CreateStaffMember::class)
        ->fillForm(['name' => 'Ana', 'role' => 'cashier', 'pin' => '4321', 'pin_confirmation' => '4321'])
        ->call('create')
        ->assertHasNoFormErrors();

    $member = StaffMember::query()->where('name', 'Ana')->firstOrFail();

    expect($member->merchant_id)->toBe($this->owner->merchant_id)
        ->and($member->role)->toBe(StaffRole::Cashier)
        ->and($member->pin_hash)->not->toBe('4321')
        ->and(password_verify('4321', $member->pin_hash))->toBeTrue()
        ->and(password_get_info($member->pin_hash)['options']['cost'] ?? null)->toBe(10);
});

it('rechaza PIN mal formado o sin confirmar', function (array $data, string $field): void {
    Livewire::test(CreateStaffMember::class)
        ->fillForm(['name' => 'Ana', 'role' => 'cashier', ...$data])
        ->call('create')
        ->assertHasFormErrors([$field]);
})->with([
    'corto' => [['pin' => '12', 'pin_confirmation' => '12'], 'pin'],
    'letras' => [['pin' => 'abcd', 'pin_confirmation' => 'abcd'], 'pin'],
    'largo' => [['pin' => '1234567', 'pin_confirmation' => '1234567'], 'pin'],
    'distinto' => [['pin' => '1234', 'pin_confirmation' => '4321'], 'pin'],
]);

it('no deja repetir el PIN dentro del comercio', function (): void {
    StaffMember::factory()->for($this->owner->merchant)->pin('5555')->create();

    Livewire::test(CreateStaffMember::class)
        ->fillForm(['name' => 'Beto', 'role' => 'cashier', 'pin' => '5555', 'pin_confirmation' => '5555'])
        ->call('create')
        ->assertHasFormErrors(['pin']);
});

it('si deja el mismo PIN que usa otro comercio', function (): void {
    StaffMember::factory()->pin('5555')->create();

    Livewire::test(CreateStaffMember::class)
        ->fillForm(['name' => 'Beto', 'role' => 'cashier', 'pin' => '5555', 'pin_confirmation' => '5555'])
        ->call('create')
        ->assertHasNoFormErrors();
});

it('cambia el PIN solo si se escribe uno nuevo', function (): void {
    $member = StaffMember::factory()->for($this->owner->merchant)->pin('1111')->create();

    Livewire::test(EditStaffMember::class, ['record' => $member->getKey()])
        ->fillForm(['name' => 'Ana Maria'])
        ->call('save')
        ->assertHasNoFormErrors();

    expect(password_verify('1111', $member->refresh()->pin_hash))->toBeTrue()
        ->and($member->name)->toBe('Ana Maria');

    Livewire::test(EditStaffMember::class, ['record' => $member->getKey()])
        ->fillForm(['pin' => '2468', 'pin_confirmation' => '2468'])
        ->call('save')
        ->assertHasNoFormErrors();

    expect(password_verify('2468', $member->refresh()->pin_hash))->toBeTrue();
});

it('no muestra el PIN al editar', function (): void {
    $member = StaffMember::factory()->for($this->owner->merchant)->create();

    Livewire::test(EditStaffMember::class, ['record' => $member->getKey()])
        ->assertFormSet(['pin' => null]);
});

it('desactiva a una persona y pide PIN nuevo para reactivarla', function (): void {
    $member = StaffMember::factory()->for($this->owner->merchant)->create();

    Livewire::test(EditStaffMember::class, ['record' => $member->getKey()])
        ->fillForm(['is_active' => false])
        ->call('save')
        ->assertHasNoFormErrors();

    expect($member->refresh()->is_active)->toBeFalse();

    Livewire::test(EditStaffMember::class, ['record' => $member->getKey()])
        ->fillForm(['is_active' => true])
        ->call('save')
        ->assertHasFormErrors(['pin']);

    Livewire::test(EditStaffMember::class, ['record' => $member->getKey()])
        ->fillForm(['is_active' => true, 'pin' => '9876', 'pin_confirmation' => '9876'])
        ->call('save')
        ->assertHasNoFormErrors();

    expect($member->refresh()->is_active)->toBeTrue();
});

it('lista solo las personas del comercio', function (): void {
    $mine = StaffMember::factory()->for($this->owner->merchant)->create();
    $other = StaffMember::factory()->create();

    Livewire::test(ListStaffMembers::class)
        ->assertCanSeeTableRecords([$mine])
        ->assertCanNotSeeTableRecords([$other]);
});
