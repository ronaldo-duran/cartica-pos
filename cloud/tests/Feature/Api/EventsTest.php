<?php

declare(strict_types=1);

use App\Models\Category;
use App\Models\Product;
use App\Models\Register;
use App\Models\RegisterEvent;
use App\Models\RejectedEvent;
use App\Models\StaffMember;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;

/*
| Subida de eventos de la caja (spec 004).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 15:30:00');
    $this->token = 'crt_'.str_repeat('e', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
    $this->staff = StaffMember::factory()->for($this->merchant)->create();
    $this->product = Product::factory()
        ->for(Category::factory()->for($this->merchant))
        ->create(['merchant_id' => $this->merchant->id]);
});

/**
 * @param  array<string, mixed>  $overrides
 * @return array<string, mixed>
 */
function soldOutEvent(string $productId, bool $soldOut = true, array $overrides = []): array
{
    return array_merge([
        'id' => (string) Str::ulid(),
        'type' => 'product.availability_changed',
        'schema_version' => 1,
        'occurred_at' => now()->subSeconds(5)->toIso8601ZuluString(),
        'staff_id' => null,
        'payload' => ['product_id' => $productId, 'is_sold_out' => $soldOut],
    ], $overrides);
}

/**
 * @param  list<array<string, mixed>>  $events
 */
function upload(string $token, array $events, ?string $sentAt = null, ?string $version = '0.1.0'): Illuminate\Testing\TestResponse
{
    $headers = $version === null ? [] : ['X-App-Version' => $version];

    return test()->withToken($token)->postJson('/api/v1/events', [
        'sent_at' => $sentAt ?? now()->toIso8601ZuluString(),
        'events' => $events,
    ], $headers);
}

it('guarda el lote y responde con la forma del contrato', function (): void {
    $event = soldOutEvent($this->product->id, overrides: ['staff_id' => $this->staff->id]);

    $json = upload($this->token, [$event])
        ->assertOk()
        ->assertJsonPath('results.0', ['id' => $event['id'], 'status' => 'accepted'])
        ->json();

    $stored = RegisterEvent::query()->findOrFail($event['id']);

    expect(json_shape($json))->toBe(json_shape(contract_example('events-response')))
        ->and($stored->register_id)->toBe($this->register->id)
        ->and($stored->merchant_id)->toBe($this->merchant->id)
        ->and($stored->staff_member_id)->toBe($this->staff->id)
        ->and($stored->payload)->toBe($event['payload'])
        ->and($stored->needs_review)->toBeFalse()
        ->and($this->register->fresh()?->last_synced_at?->equalTo(now()))->toBeTrue();
});

it('acepta el ejemplo del contrato tal cual', function (): void {
    $example = contract_example('events-request');
    $example['events'][0]['staff_id'] = $this->staff->id;
    $example['events'][0]['payload']['product_id'] = $this->product->id;
    $example['sent_at'] = now()->toIso8601ZuluString();

    $this->withToken($this->token)
        ->postJson('/api/v1/events', $example, ['X-App-Version' => '0.1.0'])
        ->assertOk()
        ->assertJsonPath('results.0.status', 'accepted');
});

it('no duplica un lote reenviado (CA-004-01)', function (): void {
    $events = [soldOutEvent($this->product->id), soldOutEvent($this->product->id, false)];

    upload($this->token, $events)->assertOk();
    upload($this->token, $events)
        ->assertOk()
        ->assertJsonPath('results.0.status', 'duplicate')
        ->assertJsonPath('results.1.status', 'duplicate');

    expect(RegisterEvent::query()->count())->toBe(2);
});

it('recibe un dia sin internet en orden (CA-004-02)', function (): void {
    $events = [];
    for ($i = 0; $i < 200; $i++) {
        $events[] = soldOutEvent($this->product->id, $i % 2 === 0, [
            'occurred_at' => now()->subHours(8)->addMinutes($i)->toIso8601ZuluString(),
        ]);
    }

    foreach (array_chunk($events, 100) as $batch) {
        upload($this->token, $batch)->assertOk();
    }

    expect(RegisterEvent::query()->orderBy('id')->pluck('id')->all())->toBe(array_column($events, 'id'))
        ->and($this->product->fresh()?->is_sold_out)->toBeFalse();
});

it('deja en cuarentena solo el evento invalido (CA-004-03)', function (): void {
    $events = [
        soldOutEvent($this->product->id),
        soldOutEvent($this->product->id),
        soldOutEvent($this->product->id, overrides: ['payload' => ['is_sold_out' => 'tal vez']]),
        soldOutEvent($this->product->id),
    ];

    upload($this->token, $events)
        ->assertOk()
        ->assertJsonPath('results.0.status', 'accepted')
        ->assertJsonPath('results.1.status', 'accepted')
        ->assertJsonPath('results.2.status', 'rejected')
        ->assertJsonPath('results.2.error', 'invalid_payload: product_id, is_sold_out')
        ->assertJsonPath('results.3.status', 'accepted');

    $rejected = RejectedEvent::query()->sole();

    expect(RegisterEvent::query()->count())->toBe(3)
        ->and($rejected->event_id)->toBe($events[2]['id'])
        ->and($rejected->register_id)->toBe($this->register->id)
        ->and($rejected->type)->toBe('product.availability_changed');
});

it('rechaza un rechazado reenviado sin repetir la fila', function (): void {
    $bad = soldOutEvent($this->product->id, overrides: ['type' => 'order.teleported']);

    upload($this->token, [$bad])->assertJsonPath('results.0.error', 'unknown_type');
    upload($this->token, [$bad])->assertJsonPath('results.0.error', 'unknown_type');

    expect(RejectedEvent::query()->count())->toBe(1);
});

it('rechaza eventos con problemas', function (array $overrides, string $error): void {
    upload($this->token, [soldOutEvent($this->product->id, overrides: $overrides)])
        ->assertOk()
        ->assertJsonPath('results.0.status', 'rejected')
        ->assertJsonPath('results.0.error', $error);

    expect(RegisterEvent::query()->count())->toBe(0);
})->with([
    'sin ULID' => [['id' => 'no-es-ulid'], 'invalid_envelope: id'],
    'sin hora' => [['occurred_at' => null], 'invalid_envelope: occurred_at'],
    'payload que no es objeto' => [['payload' => 'texto'], 'invalid_envelope: payload'],
    'tipo desconocido' => [['type' => 'order.teleported'], 'unknown_type'],
    'esquema futuro' => [['schema_version' => 9], 'unsupported_schema'],
    'persona inexistente' => [['staff_id' => '01M9H5X0000000000000000099'], 'unknown_staff'],
]);

it('rechaza a una persona de otro comercio', function (): void {
    $stranger = StaffMember::factory()->create();

    upload($this->token, [soldOutEvent($this->product->id, overrides: ['staff_id' => $stranger->id])])
        ->assertJsonPath('results.0.error', 'unknown_staff');
});

it('rechaza un ULID que ya subio otra caja', function (): void {
    $otherToken = 'crt_'.str_repeat('o', 40);
    Register::factory()->linkedWith($otherToken)->create();
    $event = soldOutEvent($this->product->id);

    upload($otherToken, [$event])->assertOk();
    upload($this->token, [$event])->assertJsonPath('results.0.error', 'id_conflict');
});

it('rechaza lotes mal formados sin guardar nada', function (mixed $events): void {
    $this->withToken($this->token)
        ->postJson('/api/v1/events', ['sent_at' => now()->toIso8601ZuluString(), 'events' => $events], ['X-App-Version' => '0.1.0'])
        ->assertUnprocessable();

    expect(RegisterEvent::query()->count())->toBe(0);
})->with([
    'vacio' => [[]],
    'mas de 100' => [fn (): array => array_fill(0, 101, ['id' => 'x'])],
    'no es lista' => [['a' => ['id' => 'x']]],
]);

it('pide la hora de envio', function (): void {
    $this->withToken($this->token)
        ->postJson('/api/v1/events', ['events' => [soldOutEvent($this->product->id)]], ['X-App-Version' => '0.1.0'])
        ->assertUnprocessable()
        ->assertJsonValidationErrors('sent_at');
});

it('marca para revision si el reloj de la caja esta desfasado (RF-004-05)', function (): void {
    $event = soldOutEvent($this->product->id, overrides: ['occurred_at' => now()->addMinutes(30)->toIso8601ZuluString()]);

    upload($this->token, [$event], now()->addMinutes(30)->addSeconds(5)->toIso8601ZuluString())->assertOk();

    $stored = RegisterEvent::query()->findOrFail($event['id']);

    expect($stored->needs_review)->toBeTrue()
        ->and($stored->clock_skew_seconds)->toBe(1805)
        ->and($stored->correctedOccurredAt()->lte(now()))->toBeTrue()
        ->and($this->product->fresh()?->sold_out_changed_at?->lte(now()))->toBeTrue();
});

it('no marca eventos viejos si el reloj esta bien', function (): void {
    $event = soldOutEvent($this->product->id, overrides: ['occurred_at' => now()->subDays(2)->toIso8601ZuluString()]);

    upload($this->token, [$event])->assertOk();

    expect(RegisterEvent::query()->findOrFail($event['id'])->needs_review)->toBeFalse();
});

it('exige una version de la app compatible (RF-004-09)', function (?string $version): void {
    config(['pos.min_app_version' => '0.2.0']);

    upload($this->token, [soldOutEvent($this->product->id)], version: $version)
        ->assertStatus(426)
        ->assertJson(['error' => 'app_outdated', 'min_app_version' => '0.2.0']);

    expect(RegisterEvent::query()->count())->toBe(0);
})->with(['vieja' => '0.1.9', 'sin cabecera' => null, 'basura' => 'latest']);

it('acepta la version minima exacta', function (): void {
    config(['pos.min_app_version' => '0.2.0']);

    upload($this->token, [soldOutEvent($this->product->id)], version: '0.2.0')->assertOk();
});

it('el error de version sigue el contrato', function (): void {
    $json = upload($this->token, [soldOutEvent($this->product->id)], version: '0.0.1')->json();

    expect(json_shape($json))->toBe(json_shape(contract_example('error-app-outdated')));
});
