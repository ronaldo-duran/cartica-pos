<?php

declare(strict_types=1);

use App\Models\Category;
use App\Models\Product;
use App\Models\Register;
use App\Models\RegisterEvent;
use App\Support\Menu\MenuVersion;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;

/*
| Agotado desde la caja aplicado en la nube (RF-002-09, ADR 0002 punto 5).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 15:30:00');
    $this->token = 'crt_'.str_repeat('p', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
    $this->product = Product::factory()
        ->for(Category::factory()->for($this->merchant))
        ->create(['merchant_id' => $this->merchant->id]);
});

function availability(string $token, string $productId, bool $soldOut, Carbon $at, ?Carbon $sentAt = null): Illuminate\Testing\TestResponse
{
    return test()->withToken($token)->postJson('/api/v1/events', [
        'sent_at' => ($sentAt ?? now())->toIso8601ZuluString(),
        'events' => [[
            'id' => (string) Str::ulid(),
            'type' => 'product.availability_changed',
            'schema_version' => 1,
            'occurred_at' => $at->toIso8601ZuluString(),
            'staff_id' => null,
            'payload' => ['product_id' => $productId, 'is_sold_out' => $soldOut],
        ]],
    ], ['X-App-Version' => '0.1.0']);
}

it('marca el producto agotado y sube la version de la carta', function (): void {
    $version = MenuVersion::current($this->merchant->id);

    availability($this->token, $this->product->id, true, now()->subMinute())->assertOk();

    $product = $this->product->fresh();

    expect($product?->is_sold_out)->toBeTrue()
        ->and($product?->sold_out_changed_at?->timestamp)->toBe(now()->subMinute()->timestamp)
        ->and(MenuVersion::current($this->merchant->id))->toBeGreaterThan($version);
});

it('no pisa un cambio mas reciente del panel', function (): void {
    $this->product->update(['is_sold_out' => true]);

    availability($this->token, $this->product->id, false, now()->subMinutes(10))
        ->assertJsonPath('results.0.status', 'accepted');

    expect($this->product->fresh()?->is_sold_out)->toBeTrue()
        ->and(RegisterEvent::query()->count())->toBe(1);
});

it('gana el cambio de la caja si es posterior', function (): void {
    Carbon::setTestNow(now()->subHour());
    $this->product->update(['is_sold_out' => true]);
    Carbon::setTestNow(now()->addHour());

    availability($this->token, $this->product->id, false, now()->subMinute())->assertOk();

    expect($this->product->fresh()?->is_sold_out)->toBeFalse();
});

it('corrige la hora con el desfase del reloj de la caja', function (): void {
    // El panel lo marco hace 5 minutos; la caja tiene el reloj 20 minutos
    // adelantado y lo desmarco hace 10 minutos reales.
    Carbon::setTestNow(now()->subMinutes(5));
    $this->product->update(['is_sold_out' => true]);
    Carbon::setTestNow(now()->addMinutes(5));

    availability($this->token, $this->product->id, false, now()->addMinutes(10), now()->addMinutes(20))->assertOk();

    expect($this->product->fresh()?->is_sold_out)->toBeTrue();
});

it('guarda el hecho aunque el producto ya no exista', function (): void {
    availability($this->token, '01M9H5X0000000000000000077', true, now())
        ->assertJsonPath('results.0.status', 'accepted');

    expect(RegisterEvent::query()->count())->toBe(1);
});

it('no toca productos de otro comercio', function (): void {
    $foreign = Product::factory()->create();

    availability($this->token, $foreign->id, true, now())->assertOk();

    expect($foreign->fresh()?->is_sold_out)->toBeFalse();
});

it('no deja editar ni borrar un evento', function (): void {
    availability($this->token, $this->product->id, true, now())->assertOk();
    $event = RegisterEvent::query()->sole();

    expect(fn () => $event->update(['type' => 'otro']))->toThrow(LogicException::class)
        ->and(fn () => $event->delete())->toThrow(LogicException::class);
});
