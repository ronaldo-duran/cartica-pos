<?php

declare(strict_types=1);

use App\Actions\Registers\GenerateLinkCode;
use App\Enums\StaffRole;
use App\Models\Register;
use App\Models\StaffMember;
use App\Support\Registers\Secrets;

/*
| Vinculacion de una caja (RF-001-08, RF-001-09, CA-001-02).
*/

function linkPayload(string $code): array
{
    return ['code' => $code, 'device_name' => 'Tablet Samsung', 'platform' => 'android', 'app_version' => '0.1.0'];
}

it('cambia un codigo valido por el token y los datos del comercio', function (): void {
    $register = Register::factory()->create(['prefix' => 'C1']);
    StaffMember::factory()->for($register->merchant)->role(StaffRole::Owner)->pin('1111')->create(['name' => 'Ana']);
    StaffMember::factory()->create(); // de otro comercio
    $code = app(GenerateLinkCode::class)->handle($register);

    $response = $this->postJson('/api/v1/registers/link', linkPayload($code))
        ->assertCreated()
        ->assertJsonPath('register.id', $register->id)
        ->assertJsonPath('register.prefix', 'C1')
        ->assertJsonPath('merchant.id', $register->merchant_id)
        ->assertJsonCount(1, 'staff')
        ->assertJsonPath('staff.0.name', 'Ana')
        ->assertJsonPath('staff.0.role', 'owner');

    $token = $response->json('token');
    $register->refresh();

    expect($token)->toStartWith('crt_')
        ->and($register->token_hash)->toBe(Secrets::hash($token))
        ->and($register->linked_at)->not->toBeNull()
        ->and($register->device_name)->toBe('Tablet Samsung')
        ->and(password_verify('1111', (string) $response->json('staff.0.pin_hash')))->toBeTrue();
});

it('acepta el codigo en minusculas y con guion', function (): void {
    $register = Register::factory()->create();
    $code = app(GenerateLinkCode::class)->handle($register);

    $this->postJson('/api/v1/registers/link', linkPayload(strtolower(substr($code, 0, 4).'-'.substr($code, 4))))
        ->assertCreated();
});

it('no acepta un codigo usado', function (): void {
    $code = app(GenerateLinkCode::class)->handle(Register::factory()->create());

    $this->postJson('/api/v1/registers/link', linkPayload($code))->assertCreated();
    $this->postJson('/api/v1/registers/link', linkPayload($code))
        ->assertUnprocessable()
        ->assertJsonValidationErrors('code')
        ->assertJsonMissingPath('token');
});

it('no acepta un codigo vencido', function (): void {
    $code = app(GenerateLinkCode::class)->handle(Register::factory()->create());

    $this->travel(16)->minutes();

    $this->postJson('/api/v1/registers/link', linkPayload($code))->assertUnprocessable();
});

it('anula el codigo anterior al generar uno nuevo', function (): void {
    $register = Register::factory()->create();
    $old = app(GenerateLinkCode::class)->handle($register);
    $new = app(GenerateLinkCode::class)->handle($register);

    $this->postJson('/api/v1/registers/link', linkPayload($old))->assertUnprocessable();
    $this->postJson('/api/v1/registers/link', linkPayload($new))->assertCreated();
});

it('valida los datos del equipo', function (): void {
    $this->postJson('/api/v1/registers/link', ['code' => 'X', 'platform' => 'ios', 'app_version' => 'uno'])
        ->assertUnprocessable()
        ->assertJsonValidationErrors(['device_name', 'platform', 'app_version']);
});

it('vincular otra vez invalida el token anterior y quita la revocacion', function (): void {
    $register = Register::factory()->linkedWith('crt_'.str_repeat('a', 40))->revoked()->create();
    $code = app(GenerateLinkCode::class)->handle($register);

    $token = $this->postJson('/api/v1/registers/link', linkPayload($code))->assertCreated()->json('token');

    $this->withToken('crt_'.str_repeat('a', 40))->getJson('/api/v1/ping')->assertUnauthorized();
    $this->withToken($token)->getJson('/api/v1/ping')->assertOk();
    expect($register->refresh()->revoked_at)->toBeNull();
});
