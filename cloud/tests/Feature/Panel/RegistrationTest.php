<?php

declare(strict_types=1);

use App\Filament\Pages\Auth\Register;
use App\Models\LegalAcceptance;
use App\Models\Merchant;
use App\Models\User;
use App\Support\Legal\LegalDocuments;
use Filament\Auth\Notifications\VerifyEmail;
use Filament\Facades\Filament;
use Illuminate\Support\Facades\Notification;
use Livewire\Livewire;

/*
| Crear la cuenta y entrar al panel (HU-001-01, HU-001-02, RF-001-01 a
| RF-001-03).
*/

beforeEach(function (): void {
    Filament::setCurrentPanel('panel');
});

function registrationData(array $overrides = []): array
{
    return [
        'merchant_name' => 'Asadero El Fogon',
        'name' => 'Laura Gomez',
        'email' => 'laura@ejemplo.test',
        'phone' => '3001234567',
        'password' => 'una-clave-larga',
        'passwordConfirmation' => 'una-clave-larga',
        'accept_legal' => true,
        ...$overrides,
    ];
}

it('crea el comercio, el dueno y la aceptacion legal, y manda la verificacion', function (): void {
    Notification::fake();

    Livewire::test(Register::class)
        ->fillForm(registrationData())
        ->call('register')
        ->assertHasNoFormErrors();

    $user = User::query()->where('email', 'laura@ejemplo.test')->firstOrFail();
    $merchant = Merchant::query()->findOrFail($user->merchant_id);

    expect($merchant->name)->toBe('Asadero El Fogon')
        ->and($merchant->timezone)->toBe('America/Bogota')
        ->and($user->phone)->toBe('3001234567')
        ->and($user->hasVerifiedEmail())->toBeFalse()
        ->and(password_verify('una-clave-larga', $user->password))->toBeTrue()
        ->and(LegalAcceptance::query()->where('user_id', $user->id)->pluck('document')->sort()->values()->all())
        ->toBe(['privacy', 'terms']);

    $acceptance = LegalAcceptance::query()->where('document', 'terms')->firstOrFail();
    expect($acceptance->version)->toBe(config('legal.version'))
        ->and($acceptance->text_hash)->toBe(LegalDocuments::textHash('terms'))
        ->and($acceptance->ip_address)->toBe('127.0.0.1');

    Notification::assertSentTo($user, VerifyEmail::class);
});

it('exige aceptar los terminos', function (): void {
    Livewire::test(Register::class)
        ->fillForm(registrationData(['accept_legal' => false]))
        ->call('register')
        ->assertHasFormErrors(['accept_legal' => 'accepted']);

    expect(Merchant::query()->count())->toBe(0);
});

it('exige contrasena de al menos 8 y un celular valido', function (): void {
    Livewire::test(Register::class)
        ->fillForm(registrationData(['password' => 'corta', 'passwordConfirmation' => 'corta', 'phone' => '12345']))
        ->call('register')
        ->assertHasFormErrors(['password', 'phone']);
});

it('no deja entrar al panel sin verificar el correo (RF-001-02)', function (): void {
    $this->actingAs(User::factory()->unverified()->create())
        ->get('/panel')
        ->assertRedirect('/panel/email-verification/prompt');
});

it('deja entrar al dueno verificado', function (): void {
    $this->actingAs(User::factory()->create())->get('/panel')->assertOk();
});

it('muestra las paginas publicas de entrada, registro, recuperacion y documentos', function (string $url): void {
    $this->get($url)->assertOk();
})->with(['/panel/login', '/panel/registro', '/panel/password-reset/request', '/legal/terms', '/legal/privacy']);

it('responde 404 a un documento legal que no existe', function (): void {
    $this->get('/legal/otro')->assertNotFound();
});
