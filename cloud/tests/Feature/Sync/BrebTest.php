<?php

declare(strict_types=1);

use App\Enums\PaymentMethod;
use App\Filament\Resources\Merchants\Pages\EditMerchant;
use App\Filament\Resources\Shifts\ShiftResource;
use App\Http\Api\V1\Resources\MenuSnapshot;
use App\Models\Merchant;
use App\Models\Payment;
use App\Models\Register;
use App\Models\Shift;
use App\Models\StaffMember;
use App\Models\User;
use App\Support\Menu\MenuVersion;
use App\Support\Photos\PhotoStore;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;

/*
| Cobro con Bre-B confirmado por SMS (spec 014).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 18:00:00');
    Storage::fake('public');
    $this->token = 'crt_'.str_repeat('b', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
    $this->cashier = StaffMember::factory()->for($this->merchant)->create();
    $this->shiftId = (string) Str::ulid();
    push_events($this->token, [sync_event('shift.opened', ['shift_id' => $this->shiftId, 'opening_cash' => 0], ['staff_id' => $this->cashier->id])]);
});

function breb_order(string $token, string $shiftId, int $sequence, array $payment): Illuminate\Testing\TestResponse
{
    $order = (string) Str::ulid();

    return push_events($token, [
        sync_event('order.created', [
            'order_id' => $order, 'number' => 'C1-000'.$sequence, 'sequence' => $sequence, 'shift_id' => $shiftId,
            'kind' => 'table', 'table_label' => (string) $sequence, 'customer' => null, 'delivery_fee' => 0,
        ]),
        sync_event('order.item_added', [
            'order_id' => $order, 'item_id' => (string) Str::ulid(), 'batch' => 1, 'product_id' => '01JF0000000000000000000012',
            'name' => 'Bandeja', 'unit_price' => 58000, 'quantity' => 1, 'modifiers' => [], 'note' => null, 'station_id' => null,
        ]),
        sync_event('order.paid', [
            'order_id' => $order, 'shift_id' => $shiftId, 'total' => 58000,
            'payments' => [array_merge(['method' => 'breb', 'amount' => 58000], $payment)],
            'cash_tendered' => 0, 'change' => 0,
        ]),
    ]);
}

it('guarda como se confirmo cada pago y el cierre lo separa (RF-014-07, RNF-014-01)', function (): void {
    breb_order($this->token, $this->shiftId, 1, [
        'confirmation' => 'sms',
        'sms' => ['sender' => '85954', 'received_at' => '2026-12-11T17:59:30Z', 'reference_last4' => '4821'],
    ])->assertJsonMissing(['status' => 'rejected']);
    breb_order($this->token, $this->shiftId, 2, ['confirmation' => 'manual', 'sms' => null])
        ->assertJsonMissing(['status' => 'rejected']);

    $sms = Payment::query()->where('confirmation', 'sms')->sole();
    expect($sms->method)->toBe(PaymentMethod::Breb)
        ->and($sms->sms_sender)->toBe('85954')
        ->and($sms->sms_reference)->toBe('4821')
        ->and($sms->sms_received_at?->toIso8601ZuluString())->toBe('2026-12-11T17:59:30Z')
        ->and(Payment::query()->where('confirmation', 'manual')->count())->toBe(1)
        ->and(ShiftResource::brebSplit(Shift::query()->findOrFail($this->shiftId)))->toBe('1 por SMS · 1 a mano')
        ->and(PaymentMethod::Breb->label())->toBe('Bre-B');
});

it('un pago Bre-B sin confirmacion se rechaza', function (): void {
    breb_order($this->token, $this->shiftId, 1, [])
        ->assertJsonPath('results.2.error', 'invalid_payload: payments.0.confirmation');
});

it('la llave, el QR y los remitentes llegan a la caja con la carta (RF-014-01, RF-014-06)', function (): void {
    expect(MenuSnapshot::for($this->merchant->id, -1)['breb'])->toBeNull();

    $owner = User::factory()->for($this->merchant)->create();
    app(Tenant::class)->forget();
    Filament::setCurrentPanel('panel');
    $this->actingAs($owner);
    $version = MenuVersion::current($this->merchant->id);

    Livewire::test(EditMerchant::class, ['record' => $this->merchant->id])
        ->set('data.breb_key', '@asadero')
        ->set('data.breb_senders', ['85954', '899'])
        ->set('data.breb_qr_path', [UploadedFile::fake()->createWithContent('qr.png', test_photo(900, 900))])
        ->call('save')
        ->assertHasNoFormErrors();

    $merchant = Merchant::query()->findOrFail($this->merchant->id);
    expect($merchant->breb_qr_path)->toStartWith('breb/')->toEndWith('.png')
        ->and(MenuVersion::current($this->merchant->id))->toBe($version + 1);

    [$width] = (array) getimagesizefromstring((string) Storage::disk('public')->get((string) $merchant->breb_qr_path));
    expect($width)->toBe(600);

    app(Tenant::class)->forget();
    $breb = MenuSnapshot::for($this->merchant->id, -1)['breb'];
    expect($breb['key'])->toBe('@asadero')
        ->and($breb['senders'])->toBe(['85954', '899'])
        ->and($breb['phrase'])->toBeNull()
        ->and($breb['qr'])->toStartWith('data:image/png;base64,');

    // Guardar sin cambios no sube la version; quitar los remitentes deja null.
    $merchant->update(['breb_senders' => []]);
    expect($merchant->fresh()?->breb_senders)->toBeNull();
    $old = (string) $merchant->breb_qr_path;
    $merchant->fresh()?->update(['breb_qr_path' => null]);
    expect(Storage::disk('public')->exists($old))->toBeFalse()
        ->and(PhotoStore::dataUri(null))->toBeNull();
});

it('rechaza un QR que no es imagen', function (): void {
    expect(fn () => PhotoStore::storeQr(UploadedFile::fake()->createWithContent('qr.png', 'no soy imagen')))
        ->toThrow(ValidationException::class);
});
