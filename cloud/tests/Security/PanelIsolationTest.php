<?php

declare(strict_types=1);

use App\Filament\Resources\Merchants\Pages\EditMerchant;
use App\Filament\Resources\Registers\Pages\EditRegister;
use App\Filament\Resources\StaffMembers\Pages\EditStaffMember;
use App\Models\Merchant;
use App\Models\Register;
use App\Models\StaffMember;
use App\Models\User;
use App\Policies\MerchantPolicy;
use App\Policies\RegisterPolicy;
use App\Policies\StaffMemberPolicy;
use Filament\Facades\Filament;
use Livewire\Livewire;
use OwenIt\Auditing\Models\Audit;

/*
| IDOR en el panel (RNF-001-02, CA-001-01): el recurso de otro comercio da
| 404 y no revela que existe.
*/

beforeEach(function (): void {
    Filament::setCurrentPanel('panel');
    $this->actingAs(User::factory()->create());
});

it('no abre la persona de otro comercio', function (): void {
    $other = StaffMember::factory()->create();

    $this->get('/panel/staff-members/'.$other->id.'/edit')->assertNotFound();
});

it('no abre la caja de otro comercio', function (): void {
    $other = Register::factory()->create();

    $this->get('/panel/registers/'.$other->id.'/edit')->assertNotFound();
});

it('no abre el comercio ajeno', function (): void {
    $other = Merchant::factory()->create();

    $this->get('/panel/merchants/'.$other->id.'/edit')->assertNotFound();
});

it('no deja montar el formulario de un recurso ajeno', function (string $page, string $factory): void {
    $record = $factory::factory()->create();

    Livewire::test($page, ['record' => $record->getKey()])->assertNotFound();
})->with([
    [EditStaffMember::class, StaffMember::class],
    [EditRegister::class, Register::class],
    [EditMerchant::class, Merchant::class],
]);

it('niega en la Policy aunque el scope no estuviera', function (): void {
    $user = User::factory()->create();
    $foreignRegister = Register::factory()->create();
    $foreignMember = StaffMember::factory()->create();
    $foreignMerchant = Merchant::factory()->create();

    expect((new RegisterPolicy)->update($user, $foreignRegister))->toBeFalse()
        ->and((new StaffMemberPolicy)->view($user, $foreignMember))->toBeFalse()
        ->and((new MerchantPolicy)->update($user, $foreignMerchant))->toBeFalse()
        ->and((new MerchantPolicy)->create($user))->toBeFalse()
        ->and((new RegisterPolicy)->delete($user, $foreignRegister))->toBeFalse();
});

it('no deja secretos en la auditoria', function (): void {
    $member = StaffMember::factory()->create();
    $register = Register::factory()->linkedWith('crt_'.str_repeat('s', 40))->create();
    $register->name = 'Cambiada';
    $register->save();

    $values = Audit::query()->get()->map(fn (Audit $audit): string => json_encode([$audit->old_values, $audit->new_values]))->implode(' ');

    expect($values)->not->toContain('pin_hash')
        ->not->toContain('token_hash')
        ->not->toContain($member->pin_hash)
        ->not->toContain('password');
});
