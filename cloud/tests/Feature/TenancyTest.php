<?php

declare(strict_types=1);

use App\Models\Concerns\BelongsToMerchant;
use App\Models\Merchant;
use App\Models\Register;
use App\Models\StaffMember;
use App\Models\User;
use App\Support\Tenancy\Tenant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Schema;

/*
| Aislamiento por comercio (RNF-001-01).
*/

it('obliga a usar BelongsToMerchant en todo modelo con merchant_id', function (): void {
    $exempt = [User::class];

    foreach (glob(app_path('Models/*.php')) ?: [] as $file) {
        $class = 'App\\Models\\'.basename($file, '.php');

        if (! is_subclass_of($class, Model::class) || in_array($class, $exempt, true)) {
            continue;
        }

        /** @var Model $model */
        $model = new $class;

        if (Schema::hasColumn($model->getTable(), 'merchant_id')) {
            expect(in_array(BelongsToMerchant::class, class_uses_recursive($class), true))->toBeTrue($class.' no usa BelongsToMerchant');
        }
    }
});

it('filtra las consultas por el comercio de la caja', function (): void {
    $mine = Register::factory()->create();
    $other = Register::factory()->create();

    app(Tenant::class)->actAsRegister($mine);

    expect(Register::query()->pluck('id')->all())->toBe([$mine->id])
        ->and(Register::query()->find($other->id))->toBeNull();
});

it('filtra las consultas por el comercio del dueno con sesion', function (): void {
    $user = User::factory()->create();
    StaffMember::factory()->for($user->merchant)->create();
    StaffMember::factory()->create();

    $this->actingAs($user);

    expect(StaffMember::query()->count())->toBe(1);
});

it('asigna el comercio de la peticion al crear', function (): void {
    $merchant = Merchant::factory()->create();
    app(Tenant::class)->actAsMerchant($merchant->id);

    $register = Register::query()->create(['name' => 'Barra', 'prefix' => 'BAR']);

    expect($register->merchant_id)->toBe($merchant->id);
});

it('no filtra sin comercio en la peticion (consola, semillas)', function (): void {
    Register::factory()->count(2)->create();

    expect(Register::query()->count())->toBe(2);
});

it('olvida el comercio entre peticiones', function (): void {
    $tenant = app(Tenant::class);
    $tenant->actAsRegister(Register::factory()->create());
    $tenant->forget();

    expect($tenant->merchantId())->toBeNull()->and($tenant->register())->toBeNull();
});
