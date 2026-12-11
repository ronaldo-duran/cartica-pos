<?php

declare(strict_types=1);

use App\Models\Category;
use App\Models\Merchant;
use App\Models\ModifierGroup;
use App\Models\Product;
use App\Models\Register;
use App\Models\Station;
use App\Support\Menu\MenuVersion;

/*
| Carta para la caja por versiones (RF-002-05 a RF-002-08).
*/

beforeEach(function (): void {
    $this->token = 'crt_'.str_repeat('m', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
});

function menuFor(string $token, int $since = -1): Illuminate\Testing\TestResponse
{
    return test()->withToken($token)->getJson('/api/v1/menu?since='.$since);
}

it('entrega la carta completa con la forma del contrato', function (): void {
    $station = Station::factory()->for($this->merchant)->create();
    $category = Category::factory()->for($this->merchant)->create(['name' => 'Fritos']);
    $group = ModifierGroup::factory()->for($this->merchant)->withOptions(['Aji' => 0, 'Queso' => 1500])->create();
    $product = Product::factory()->for($category)->create(['name' => 'Empanada', 'price' => 2500, 'station_id' => $station->id, 'description' => 'De carne']);
    $product->update(['is_sold_out' => false, 'sold_out_changed_at' => now()]);
    $product->modifierGroups()->attach($group->id);
    app(App\Support\Tenancy\Tenant::class)->forget();
    $this->merchant->update(['breb_key' => '@asaderodeejemplo', 'breb_senders' => ['85954']]);
    App\Support\Floor\FloorLayout::save($this->merchant->id, ['areas' => [[
        'name' => 'Salon', 'width' => 20, 'height' => 14,
        'tables' => [['name' => '4', 'seats' => 4, 'shape' => 'round', 'x' => 2, 'y' => 3, 'width' => 2, 'height' => 2, 'is_active' => true]],
        'elements' => [['kind' => 'bar', 'label' => 'Barra', 'x' => 0, 'y' => 0, 'width' => 6, 'height' => 2]],
    ]]]);

    $json = menuFor($this->token)
        ->assertOk()
        ->assertJsonPath('changed', true)
        ->assertJsonPath('products.0.name', 'Empanada')
        ->assertJsonPath('products.0.price', 2500)
        ->assertJsonPath('products.0.modifier_group_ids', [$group->id])
        ->assertJsonPath('modifier_groups.0.options.1.price', 1500)
        ->json();

    expect(json_shape($json))->toBe(json_shape(contract_example('menu')))
        ->and($json['version'])->toBe(MenuVersion::current($this->merchant->id));
});

it('responde sin carta si la caja ya tiene la ultima version', function (): void {
    Category::factory()->for($this->merchant)->create();
    $version = MenuVersion::current($this->merchant->id);

    $json = menuFor($this->token, $version)->assertOk()->json();

    expect($json)->toBe(['version' => $version, 'changed' => false])
        ->and(json_shape($json))->toBe(json_shape(contract_example('menu-unchanged')));
});

it('sube la version con cada cambio de la carta (RF-002-05)', function (): void {
    $category = Category::factory()->for($this->merchant)->create();
    $v1 = MenuVersion::current($this->merchant->id);

    $product = Product::factory()->for($category)->create();
    $v2 = MenuVersion::current($this->merchant->id);

    $product->update(['price' => 9900]);
    $v3 = MenuVersion::current($this->merchant->id);

    $group = ModifierGroup::factory()->for($this->merchant)->create();
    $v4 = MenuVersion::current($this->merchant->id);
    $product->modifierGroups()->attach($group->id);
    $v5 = MenuVersion::current($this->merchant->id);
    $product->modifierGroups()->detach($group->id);
    $v6 = MenuVersion::current($this->merchant->id);

    $product->delete();
    $v7 = MenuVersion::current($this->merchant->id);

    expect([$v1, $v2, $v3, $v4, $v5, $v6, $v7])->each->toBeInt()
        ->and($v2)->toBeGreaterThan($v1)
        ->and($v3)->toBeGreaterThan($v2)
        ->and($v5)->toBeGreaterThan($v4)
        ->and($v6)->toBeGreaterThan($v5)
        ->and($v7)->toBeGreaterThan($v6);
});

it('no sube la version de otro comercio', function (): void {
    $other = Merchant::factory()->create();
    $before = MenuVersion::current($other->id);

    Category::factory()->for($this->merchant)->create();

    expect(MenuVersion::current($other->id))->toBe($before);
});

it('no manda lo inactivo (RF-002-08)', function (): void {
    $active = Category::factory()->for($this->merchant)->create();
    $hidden = Category::factory()->for($this->merchant)->create(['is_active' => false]);
    Product::factory()->for($active)->create(['name' => 'Visible']);
    Product::factory()->for($active)->create(['name' => 'Apagado', 'is_active' => false]);
    Product::factory()->for($hidden)->create(['name' => 'En categoria apagada']);

    menuFor($this->token)
        ->assertJsonCount(1, 'categories')
        ->assertJsonCount(1, 'products')
        ->assertJsonPath('products.0.name', 'Visible');
});

it('nunca manda la carta de otro comercio', function (): void {
    Product::factory()->create(['name' => 'Ajeno']);

    menuFor($this->token)->assertOk()->assertDontSee('Ajeno')->assertJsonCount(0, 'products');
});

it('anota la hora del agotado cuando cambia', function (): void {
    $product = Product::factory()->for(Category::factory()->for($this->merchant))->create();
    expect($product->sold_out_changed_at)->toBeNull();

    $this->freezeTime();
    $product->update(['is_sold_out' => true]);

    expect($product->refresh()->sold_out_changed_at?->timestamp)->toBe(now()->timestamp);
});

it('exige el token de la caja', function (): void {
    $this->getJson('/api/v1/menu')->assertUnauthorized();
});
