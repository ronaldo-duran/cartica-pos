<?php

declare(strict_types=1);

use App\Actions\Registers\GenerateLinkCode;
use App\Models\Register;
use App\Models\StaffMember;
use Illuminate\Support\Facades\RateLimiter;

/*
| Autenticacion de la caja, revocacion e IDOR en la API (RNF-001-02,
| RNF-001-04, RNF-001-05, CA-001-01, CA-001-04).
*/

it('rechaza sin token, con token ajeno al formato o desconocido', function (?string $token): void {
    $request = $token === null ? $this : $this->withToken($token);

    $request->getJson('/api/v1/bootstrap')->assertUnauthorized()->assertExactJson(['error' => 'unauthenticated']);
})->with([
    'sin token' => [null],
    'otro formato' => ['abc'],
    'desconocido' => ['crt_'.str_repeat('z', 40)],
]);

it('le dice a la caja revocada que fue revocada (CA-001-04)', function (): void {
    $token = 'crt_'.str_repeat('r', 40);
    Register::factory()->linkedWith($token)->revoked()->create();

    $this->withToken($token)->getJson('/api/v1/bootstrap')
        ->assertUnauthorized()
        ->assertExactJson(['error' => 'register_revoked']);
});

it('nunca entrega datos de otro comercio (CA-001-01)', function (): void {
    $token = 'crt_'.str_repeat('m', 40);
    $mine = Register::factory()->linkedWith($token)->create();
    $foreign = StaffMember::factory()->create(['name' => 'Ajena']);

    $this->withToken($token)->getJson('/api/v1/bootstrap')
        ->assertOk()
        ->assertJsonPath('merchant.id', $mine->merchant_id)
        ->assertDontSee($foreign->id)
        ->assertDontSee('Ajena');
});

it('no guarda el token en claro', function (): void {
    $code = app(GenerateLinkCode::class)->handle(Register::factory()->create());

    $token = $this->postJson('/api/v1/registers/link', [
        'code' => $code, 'device_name' => 'PC', 'platform' => 'windows', 'app_version' => '0.1.0',
    ])->json('token');

    expect(Register::query()->where('token_hash', $token)->exists())->toBeFalse();
});

it('limita los intentos de vinculacion por IP', function (): void {
    RateLimiter::clear('link|127.0.0.1');

    foreach (range(1, 5) as $ignored) {
        $this->postJson('/api/v1/registers/link', ['code' => 'NOEXISTE'])->assertUnprocessable();
    }

    $this->postJson('/api/v1/registers/link', ['code' => 'NOEXISTE'])->assertTooManyRequests();
});

it('no expone el hash del token ni el del PIN en la serializacion normal', function (): void {
    $register = Register::factory()->linkedWith('crt_'.str_repeat('h', 40))->create();
    $member = StaffMember::factory()->create();

    expect($register->toArray())->not->toHaveKey('token_hash')
        ->and($member->toArray())->not->toHaveKey('pin_hash');
});

it('la subida de eventos exige token y respeta la revocacion', function (): void {
    $token = 'crt_'.str_repeat('v', 40);
    Register::factory()->linkedWith($token)->revoked()->create();
    $body = ['sent_at' => now()->toIso8601ZuluString(), 'events' => [['id' => 'x']]];

    $this->postJson('/api/v1/events', $body, ['X-App-Version' => '0.1.0'])->assertUnauthorized();
    $this->withToken($token)->postJson('/api/v1/events', $body, ['X-App-Version' => '0.1.0'])
        ->assertUnauthorized()
        ->assertExactJson(['error' => 'register_revoked']);
});

it('una caja no puede subir eventos a nombre de otra caja ni otro comercio', function (): void {
    $token = 'crt_'.str_repeat('w', 40);
    $mine = Register::factory()->linkedWith($token)->create();
    $foreign = Register::factory()->create();

    $this->withToken($token)->postJson('/api/v1/events', [
        'sent_at' => now()->toIso8601ZuluString(),
        'events' => [[
            'id' => (string) Illuminate\Support\Str::ulid(),
            'type' => 'product.availability_changed',
            'schema_version' => 1,
            'occurred_at' => now()->toIso8601ZuluString(),
            'staff_id' => null,
            'register_id' => $foreign->id,
            'merchant_id' => $foreign->merchant_id,
            'payload' => ['product_id' => '01M9H5X0000000000000000010', 'is_sold_out' => true],
        ]],
    ], ['X-App-Version' => '0.1.0'])->assertOk();

    $event = App\Models\RegisterEvent::query()->withoutGlobalScopes()->sole();

    expect($event->register_id)->toBe($mine->id)
        ->and($event->merchant_id)->toBe($mine->merchant_id);
});
