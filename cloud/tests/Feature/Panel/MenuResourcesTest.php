<?php

declare(strict_types=1);

use App\Filament\Resources\Categories\Pages\ManageCategories;
use App\Filament\Resources\ModifierGroups\Pages\CreateModifierGroup;
use App\Filament\Resources\Products\Pages\CreateProduct;
use App\Filament\Resources\Products\Pages\EditProduct;
use App\Filament\Resources\Products\Pages\ListProducts;
use App\Filament\Resources\Stations\Pages\ManageStations;
use App\Models\Category;
use App\Models\ModifierGroup;
use App\Models\Product;
use App\Models\Station;
use App\Models\User;
use App\Support\Menu\MenuVersion;
use Filament\Actions\Testing\TestAction;
use Filament\Facades\Filament;
use Livewire\Livewire;

/*
| Armar la carta en el panel (HU-002-01, RF-002-01 a RF-002-04).
*/

beforeEach(function (): void {
    Filament::setCurrentPanel('panel');
    $this->owner = User::factory()->create();
    $this->merchant = $this->owner->merchant;
    $this->actingAs($this->owner);
});

it('crea una categoria del comercio', function (): void {
    Livewire::test(ManageCategories::class)
        ->callAction('create', ['name' => 'Bebidas', 'is_active' => true])
        ->assertHasNoActionErrors();

    expect(Category::query()->where('name', 'Bebidas')->value('merchant_id'))->toBe($this->merchant->id);
});

it('crea una estacion', function (): void {
    Livewire::test(ManageStations::class)
        ->callAction('create', ['name' => 'Bar'])
        ->assertHasNoActionErrors();

    expect(Station::query()->where('name', 'Bar')->exists())->toBeTrue();
});

it('crea un producto con precio entero, estacion y adicionales', function (): void {
    $category = Category::factory()->for($this->merchant)->create();
    $station = Station::factory()->for($this->merchant)->create();
    $group = ModifierGroup::factory()->for($this->merchant)->create();

    Livewire::test(CreateProduct::class)
        ->fillForm([
            'name' => 'Empanada',
            'price' => 2500,
            'category_id' => $category->id,
            'station_id' => $station->id,
            'modifierGroups' => [$group->id],
            'is_active' => true,
        ])
        ->call('create')
        ->assertHasNoFormErrors();

    $product = Product::query()->where('name', 'Empanada')->firstOrFail();
    expect($product->price)->toBe(2500)
        ->and($product->merchant_id)->toBe($this->merchant->id)
        ->and($product->modifierGroups->pluck('id')->all())->toBe([$group->id]);
});

it('rechaza precios con decimales o negativos (RNF-002-02)', function (mixed $price): void {
    Livewire::test(CreateProduct::class)
        ->fillForm(['name' => 'X', 'price' => $price, 'category_id' => Category::factory()->for($this->merchant)->create()->id])
        ->call('create')
        ->assertHasFormErrors(['price']);
})->with([['2500.5'], [-100]]);

it('no deja elegir la categoria de otro comercio', function (): void {
    $foreign = Category::factory()->create();

    Livewire::test(CreateProduct::class)
        ->fillForm(['name' => 'X', 'price' => 1000, 'category_id' => $foreign->id])
        ->call('create')
        ->assertHasFormErrors(['category_id']);
});

it('crea un grupo de adicionales con opciones y valida minimo y maximo', function (): void {
    Livewire::test(CreateModifierGroup::class)
        ->fillForm([
            'name' => 'Salsas',
            'min_choices' => 0,
            'max_choices' => 2,
            'options' => [
                ['name' => 'Aji', 'price' => 0, 'is_active' => true],
                ['name' => 'Queso', 'price' => 1500, 'is_active' => true],
            ],
        ])
        ->call('create')
        ->assertHasNoFormErrors();

    $group = ModifierGroup::query()->where('name', 'Salsas')->firstOrFail();
    expect($group->options->pluck('price', 'name')->all())->toBe(['Aji' => 0, 'Queso' => 1500])
        ->and($group->options->first()?->merchant_id)->toBe($this->merchant->id);

    Livewire::test(CreateModifierGroup::class)
        ->fillForm(['name' => 'Malo', 'min_choices' => 3, 'max_choices' => 1, 'options' => [['name' => 'A', 'price' => 0]]])
        ->call('create')
        ->assertHasFormErrors(['max_choices']);
});

it('duplica un producto inactivo con sus adicionales (RF-002-04)', function (): void {
    $group = ModifierGroup::factory()->for($this->merchant)->create();
    $product = Product::factory()->for(Category::factory()->for($this->merchant))->soldOut()->create(['name' => 'Arepa']);
    $product->modifierGroups()->attach($group->id);

    Livewire::test(ListProducts::class)
        ->callAction(TestAction::make('duplicate')->table($product))
        ->assertNotified();

    $copy = Product::query()->where('name', 'Arepa (copia)')->firstOrFail();
    expect($copy->is_active)->toBeFalse()
        ->and($copy->is_sold_out)->toBeFalse()
        ->and($copy->position)->toBeGreaterThan($product->position)
        ->and($copy->modifierGroups->pluck('id')->all())->toBe([$group->id]);
});

it('sube la version al reordenar arrastrando', function (): void {
    $category = Category::factory()->for($this->merchant)->create();
    $a = Product::factory()->for($category)->create(['position' => 0]);
    $b = Product::factory()->for($category)->create(['position' => 1]);
    $before = MenuVersion::current($this->merchant->id);

    Livewire::test(ListProducts::class)->call('reorderTable', [$b->id, $a->id]);

    expect(MenuVersion::current($this->merchant->id))->toBeGreaterThan($before)
        ->and($b->refresh()->position)->toBeLessThan($a->refresh()->position);
});

it('marca agotado desde el panel', function (): void {
    $product = Product::factory()->for(Category::factory()->for($this->merchant))->create();

    Livewire::test(EditProduct::class, ['record' => $product->getKey()])
        ->fillForm(['is_sold_out' => true])
        ->call('save')
        ->assertHasNoFormErrors();

    expect($product->refresh()->is_sold_out)->toBeTrue()->and($product->sold_out_changed_at)->not->toBeNull();
});

it('no abre productos de otro comercio', function (): void {
    $foreign = Product::factory()->create();

    $this->get('/panel/products/'.$foreign->id.'/edit')->assertNotFound();
});

it('crea la estacion Cocina con la cuenta', function (): void {
    $user = app(App\Actions\Merchants\CreateMerchantAccount::class)->handle('X', 'Y', 'z@ejemplo.test', '3001112233', 'clave-larga', null);

    expect(Station::query()->withoutGlobalScopes()->where('merchant_id', $user->merchant_id)->pluck('name')->all())->toBe(['Cocina']);
});
