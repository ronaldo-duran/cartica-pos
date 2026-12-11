<?php

declare(strict_types=1);

use App\Enums\OrderKind;
use App\Enums\OrderStatus;
use App\Filament\Pages\FloorPlan;
use App\Models\DiningArea;
use App\Models\DiningTable;
use App\Models\FloorElement;
use App\Models\Merchant;
use App\Models\Order;
use App\Models\Register;
use App\Models\User;
use App\Support\Floor\FloorLayout;
use App\Support\Menu\MenuVersion;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;

/*
| Plano del restaurante (spec 017).
*/

beforeEach(function (): void {
    $this->merchant = Merchant::factory()->create();
});

/**
 * @param  list<array<string, mixed>>  $tables
 * @param  list<array<string, mixed>>  $elements
 * @return array{areas: list<array<string, mixed>>}
 */
function floor_layout(array $tables = [], array $elements = [], int $width = 20, int $height = 14): array
{
    return ['areas' => [['name' => 'Salon', 'width' => $width, 'height' => $height, 'tables' => $tables, 'elements' => $elements]]];
}

/**
 * @return array<string, mixed>
 */
function floor_table(string $name, int $x = 0, int $y = 0, array $extra = []): array
{
    return ['name' => $name, 'seats' => 4, 'shape' => 'square', 'x' => $x, 'y' => $y, 'width' => 2, 'height' => 2, 'is_active' => true, ...$extra];
}

function floor_open_order(Merchant $merchant, string $table): void
{
    $register = Register::factory()->for($merchant)->create();
    Order::query()->withoutGlobalScopes()->forceCreate([
        'id' => (string) Str::ulid(),
        'merchant_id' => $merchant->id,
        'register_id' => $register->id,
        'number' => 'C1-0001',
        'sequence' => 1,
        'kind' => OrderKind::Table->value,
        'table_label' => $table,
        'status' => OrderStatus::Open->value,
        'created_at' => now(),
    ]);
}

it('guarda y exporta el plano completo con una sola subida de version (RF-017-01, RF-017-02)', function (): void {
    $version = MenuVersion::current($this->merchant->id);

    FloorLayout::save($this->merchant->id, floor_layout(
        [floor_table('1', 0, 0), floor_table('2', 3, 0, ['shape' => 'round', 'seats' => 2])],
        [['kind' => 'wall', 'label' => null, 'x' => 0, 'y' => 13, 'width' => 20, 'height' => 1]],
    ));

    $plan = FloorLayout::export($this->merchant->id);

    expect(MenuVersion::current($this->merchant->id))->toBe($version + 1)
        ->and($plan['areas'])->toHaveCount(1)
        ->and(array_column($plan['areas'][0]['tables'], 'name'))->toBe(['1', '2'])
        ->and($plan['areas'][0]['tables'][1]['shape'])->toBe('round')
        ->and($plan['areas'][0]['elements'][0]['kind'])->toBe('wall');
});

it('actualiza por id, permite intercambiar nombres y borra lo que ya no viene', function (): void {
    FloorLayout::save($this->merchant->id, floor_layout([floor_table('1', 0, 0), floor_table('2', 3, 0)], [['kind' => 'bar', 'x' => 0, 'y' => 5, 'width' => 4, 'height' => 1]]));
    $plan = FloorLayout::export($this->merchant->id);
    [$one, $two] = $plan['areas'][0]['tables'];

    FloorLayout::save($this->merchant->id, ['areas' => [[
        'id' => $plan['areas'][0]['id'], 'name' => 'Terraza', 'width' => 10, 'height' => 10,
        'tables' => [[...$one, 'name' => '2', 'x' => 5], [...$two, 'name' => '1']],
        'elements' => [],
    ]]]);

    expect(DiningArea::query()->withoutGlobalScopes()->sole()->name)->toBe('Terraza')
        ->and(DiningTable::query()->withoutGlobalScopes()->find($one['id'])?->name)->toBe('2')
        ->and(DiningTable::query()->withoutGlobalScopes()->find($one['id'])?->x)->toBe(5)
        ->and(FloorElement::query()->withoutGlobalScopes()->count())->toBe(0);

    FloorLayout::save($this->merchant->id, ['areas' => []]);
    expect(DiningTable::query()->withoutGlobalScopes()->count())->toBe(0);
});

it('rechaza mesas por fuera, nombres repetidos y formas raras', function (array $layout, string $message): void {
    expect(fn () => FloorLayout::save($this->merchant->id, $layout))->toThrow(ValidationException::class, $message);
})->with([
    'por fuera' => [fn () => floor_layout([floor_table('1', 19, 0)]), 'Queda por fuera del salon.'],
    'repetida' => [fn () => floor_layout([floor_table('Uno'), floor_table(' uno ', 3)]), 'Ya hay otra mesa con ese nombre.'],
    'forma' => [fn () => floor_layout([floor_table('1', 0, 0, ['shape' => 'triangulo'])]), 'shape'],
    'salon chico' => [fn () => floor_layout([], [], 2, 2), 'width'],
]);

it('una mesa con pedido abierto no se borra ni se renombra, pero se desactiva (RF-017-03)', function (): void {
    FloorLayout::save($this->merchant->id, floor_layout([floor_table('4')]));
    floor_open_order($this->merchant, '4');
    $table = FloorLayout::export($this->merchant->id)['areas'][0]['tables'][0];

    expect(fn () => FloorLayout::save($this->merchant->id, floor_layout()))->toThrow(ValidationException::class, 'La mesa 4 tiene un pedido abierto');
    expect(fn () => FloorLayout::save($this->merchant->id, floor_layout([[...$table, 'name' => '40']])))->toThrow(ValidationException::class);

    FloorLayout::save($this->merchant->id, floor_layout([[...$table, 'is_active' => false]]));
    expect(DiningTable::query()->withoutGlobalScopes()->sole()->is_active)->toBeFalse()
        ->and(FloorLayout::export($this->merchant->id, onlyActive: true)['areas'][0]['tables'])->toBe([]);
});

it('cada comercio tiene su plano; el mismo nombre de mesa vale en otro comercio', function (): void {
    $other = Merchant::factory()->create();
    FloorLayout::save($this->merchant->id, floor_layout([floor_table('1')]));
    FloorLayout::save($other->id, floor_layout([floor_table('1')]));

    expect(FloorLayout::export($this->merchant->id)['areas'][0]['tables'])->toHaveCount(1)
        ->and(DiningTable::query()->withoutGlobalScopes()->count())->toBe(2);

    $foreign = FloorLayout::export($other->id)['areas'][0];
    FloorLayout::save($this->merchant->id, ['areas' => [[...$foreign, 'name' => 'Robado']]]);
    expect(DiningArea::query()->withoutGlobalScopes()->where('merchant_id', $other->id)->sole()->name)->toBe('Salon');
});

describe('panel', function (): void {
    beforeEach(function (): void {
        $this->owner = User::factory()->for($this->merchant)->create();
        app(Tenant::class)->forget();
        Filament::setCurrentPanel('panel');
        $this->actingAs($this->owner);
    });

    it('el editor carga el plano y guarda', function (): void {
        $this->get(FloorPlan::getUrl())->assertOk()->assertSee('Guardar plano')->assertSee('+ Salon');

        Livewire::test(FloorPlan::class)
            ->call('save', floor_layout([floor_table('7', 1, 1)]))
            ->assertNotified('Plano guardado')
            ->assertDispatched('floor-saved')
            ->assertSet('plan.areas.0.tables.0.name', '7');

        Livewire::test(FloorPlan::class)
            ->call('save', floor_layout([floor_table('7', 30, 1)]))
            ->assertNotified('No se guardo el plano');

        expect(DiningTable::query()->withoutGlobalScopes()->sole()->x)->toBe(1);
    });
});
