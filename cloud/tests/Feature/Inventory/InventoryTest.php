<?php

declare(strict_types=1);

use App\Enums\StockMovementKind;
use App\Enums\SupplyUnit;
use App\Filament\Resources\Products\Pages\EditProduct;
use App\Filament\Resources\StockMovements\Pages\ListStockMovements;
use App\Filament\Resources\StockMovements\StockMovementResource;
use App\Filament\Resources\Supplies\Pages\ManageSupplies;
use App\Filament\Resources\Supplies\SupplyResource;
use App\Models\Category;
use App\Models\ModifierGroup;
use App\Models\ModifierOption;
use App\Models\Order;
use App\Models\Product;
use App\Models\RecipeLine;
use App\Models\Register;
use App\Models\StaffMember;
use App\Models\StockMovement;
use App\Models\Supply;
use App\Models\User;
use App\Policies\StockMovementPolicy;
use App\Policies\SupplyPolicy;
use App\Support\Inventory\Inventory;
use App\Support\Menu\MenuVersion;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Livewire\Livewire;

/*
| Inventario basico (spec 016).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 18:00:00');
    $this->token = 'crt_'.str_repeat('i', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
    $this->merchant = $this->register->merchant;
    $this->owner = User::factory()->for($this->merchant)->create();
    $this->cashier = StaffMember::factory()->for($this->merchant)->create();
    $category = Category::factory()->for($this->merchant)->create();
    $this->burger = Product::factory()->for($category)->create(['name' => 'Hamburguesa', 'price' => 15000]);
    $this->soda = Product::factory()->for($category)->create(['name' => 'Gaseosa', 'price' => 3500]);
    $this->bread = Supply::factory()->for($this->merchant)->create(['name' => 'Pan', 'min_stock' => 5]);
    $this->cheese = Supply::factory()->for($this->merchant)->create(['name' => 'Queso', 'unit' => SupplyUnit::Gram, 'blocks_products' => false]);
    $group = ModifierGroup::factory()->for($this->merchant)->withOptions(['Queso extra' => 2000])->create();
    $this->extraCheese = ModifierOption::query()->withoutGlobalScopes()->where('modifier_group_id', $group->id)->sole();
    RecipeLine::query()->create(['merchant_id' => $this->merchant->id, 'supply_id' => $this->bread->id, 'product_id' => $this->burger->id, 'quantity' => 1]);
    RecipeLine::query()->create(['merchant_id' => $this->merchant->id, 'supply_id' => $this->cheese->id, 'modifier_option_id' => $this->extraCheese->id, 'quantity' => 30]);
    $this->inventory = app(Inventory::class);
    $this->shiftId = (string) Str::ulid();
    push_events($this->token, [sync_event('shift.opened', ['shift_id' => $this->shiftId, 'opening_cash' => 0], ['staff_id' => $this->cashier->id])]);
});

/**
 * Pedido de la caja con sus items y, si se pide, cobrado.
 *
 * @param  list<array{0: Product, 1: int, 2?: list<ModifierOption>, 3?: bool}>  $lines
 */
function stock_order(object $test, array $lines, bool $pay = true, ?string $voidReason = null): string
{
    static $sequence = 0;
    $sequence++;
    $order = (string) Str::ulid();
    $events = [sync_event('order.created', [
        'order_id' => $order, 'number' => 'C1-'.str_pad((string) $sequence, 4, '0', STR_PAD_LEFT), 'sequence' => $sequence,
        'shift_id' => $test->shiftId, 'kind' => 'table', 'table_label' => (string) $sequence, 'customer' => null, 'delivery_fee' => 0,
    ])];
    $total = 0;
    foreach ($lines as $line) {
        [$product, $quantity] = $line;
        $options = $line[2] ?? [];
        $item = (string) Str::ulid();
        $unit = $product->price + array_sum(array_map(fn (ModifierOption $o): int => $o->price, $options));
        $events[] = sync_event('order.item_added', [
            'order_id' => $order, 'item_id' => $item, 'batch' => 1, 'product_id' => $product->id,
            'name' => $product->name, 'unit_price' => $product->price, 'quantity' => $quantity,
            'modifiers' => array_map(fn (ModifierOption $o): array => ['option_id' => $o->id, 'name' => $o->name, 'price' => $o->price], $options),
            'note' => null, 'station_id' => null,
        ]);
        if ($line[3] ?? false) {
            $events[] = sync_event('order.item_removed', ['order_id' => $order, 'item_id' => $item, 'was_sent' => false, 'reason' => null]);
        } else {
            $total += $unit * $quantity;
        }
    }
    if ($pay) {
        $events[] = sync_event('order.paid', [
            'order_id' => $order, 'shift_id' => $test->shiftId, 'total' => $total,
            'payments' => [['method' => 'cash', 'amount' => $total]], 'cash_tendered' => $total, 'change' => 0,
        ]);
    }
    if ($voidReason !== null) {
        $events[] = sync_event('order.voided', ['order_id' => $order, 'was_paid' => $pay, 'reason' => $voidReason], ['staff_id' => $test->cashier->id]);
    }
    push_events($test->token, $events)->assertJsonMissing(['status' => 'rejected']);

    return $order;
}

function fresh_stock(Supply $supply): int
{
    return Supply::query()->withoutGlobalScopes()->findOrFail($supply->id)->stock();
}

it('una venta descuenta la receta una sola vez (CA-016-01, RNF-016-02)', function (): void {
    $this->inventory->purchase($this->bread, 10, $this->owner, 'Panaderia', 'Lunes');
    $this->inventory->purchase($this->cheese, 1000, $this->owner);

    $orderId = stock_order($this, [[$this->burger, 3, [$this->extraCheese]], [$this->soda, 2]]);

    expect(fresh_stock($this->bread))->toBe(7)
        ->and(fresh_stock($this->cheese))->toBe(910);
    $sale = StockMovement::query()->withoutGlobalScopes()->where('supply_id', $this->bread->id)->where('kind', StockMovementKind::Sale)->sole();
    expect($sale->quantity)->toBe(-3)->and($sale->order_id)->toBe($orderId);

    // Volver a procesar el mismo pedido no descuenta otra vez.
    $this->inventory->applySale(Order::query()->withoutGlobalScopes()->findOrFail($orderId));
    expect(fresh_stock($this->bread))->toBe(7);
});

it('un producto sin receta, un item quitado o un pedido sin cobrar no descuentan (RF-016-03, RF-016-08)', function (): void {
    $this->inventory->purchase($this->bread, 10, $this->owner);

    stock_order($this, [[$this->soda, 4]]);
    stock_order($this, [[$this->burger, 2, [], true], [$this->soda, 1]]);
    stock_order($this, [[$this->burger, 5]], pay: false);
    stock_order($this, [[$this->burger, 1]], pay: false, voidReason: 'Se fue');

    expect(fresh_stock($this->bread))->toBe(10)
        ->and(StockMovement::query()->withoutGlobalScopes()->where('kind', StockMovementKind::Sale)->count())->toBe(0);
});

it('anular un cobro devuelve lo descontado una vez', function (): void {
    $this->inventory->purchase($this->bread, 4, $this->owner);
    $this->cashier->update(['role' => 'owner']);

    $orderId = stock_order($this, [[$this->burger, 4]], voidReason: 'Error de la caja');

    expect(fresh_stock($this->bread))->toBe(4)
        ->and(StockMovement::query()->withoutGlobalScopes()->where('kind', StockMovementKind::SaleReversal)->sole()->quantity)->toBe(4);
    // La hamburguesa se agoto con el cobro y volvio con la anulacion.
    expect($this->burger->fresh()?->is_sold_out)->toBeFalse();

    $order = Order::query()->withoutGlobalScopes()->findOrFail($orderId);
    $this->inventory->reverseSale($order);
    expect(fresh_stock($this->bread))->toBe(4);
});

it('se agota sola al acabarse y vuelve con la compra (CA-016-02, RF-016-06)', function (): void {
    $this->inventory->purchase($this->bread, 1, $this->owner);
    $version = MenuVersion::current($this->merchant->id);

    stock_order($this, [[$this->burger, 1]]);

    $burger = $this->burger->fresh();
    expect($burger?->is_sold_out)->toBeTrue()
        ->and($burger?->sold_out_by_stock)->toBeTrue()
        ->and(MenuVersion::current($this->merchant->id))->toBeGreaterThan($version);

    $this->inventory->purchase($this->bread, 6, $this->owner);
    expect($this->burger->fresh()?->is_sold_out)->toBeFalse();

    // El queso no agota: sin queso la hamburguesa sigue disponible.
    $this->inventory->waste($this->cheese, 10, $this->owner, 'Se daño');
    expect(fresh_stock($this->cheese))->toBe(-10)
        ->and($this->burger->fresh()?->is_sold_out)->toBeFalse();
});

it('un agotado puesto a mano no lo levanta el inventario', function (): void {
    $this->burger->update(['is_sold_out' => true]);
    $this->inventory->purchase($this->bread, 5, $this->owner);

    expect($this->burger->fresh()?->is_sold_out)->toBeTrue()
        ->and($this->burger->fresh()?->sold_out_by_stock)->toBeFalse();

    // Si el inventario lo agoto y luego alguien lo vuelve a agotar a mano,
    // deja de ser del inventario.
    $this->burger->update(['is_sold_out' => false]);
    $this->inventory->count($this->bread, 0, $this->owner);
    expect($this->burger->fresh()?->sold_out_by_stock)->toBeTrue();
    $this->burger->fresh()?->update(['is_sold_out' => false]);
    $this->burger->fresh()?->update(['is_sold_out' => true]);
    $this->inventory->purchase($this->bread, 2, $this->owner);
    expect($this->burger->fresh()?->is_sold_out)->toBeTrue();
});

it('compras, mermas y conteos son movimientos que no se editan (RF-016-04, RF-016-05)', function (): void {
    $this->inventory->purchase($this->bread, 20, $this->owner, 'Panaderia');
    $this->inventory->waste($this->bread, 3, $this->owner, 'Se quemaron');
    $count = $this->inventory->count($this->bread, 15, $this->owner, 'Conteo del viernes');

    expect($count->quantity)->toBe(-2)
        ->and($count->kind)->toBe(StockMovementKind::Count)
        ->and(fresh_stock($this->bread))->toBe(15)
        ->and(StockMovement::query()->withoutGlobalScopes()->where('kind', StockMovementKind::Purchase)->sole()->supplier)->toBe('Panaderia');

    expect(fn () => $count->update(['quantity' => 5]))->toThrow(LogicException::class)
        ->and(fn () => $count->delete())->toThrow(LogicException::class)
        ->and(fn () => $this->inventory->purchase($this->bread, 0, $this->owner))->toThrow(InvalidArgumentException::class)
        ->and(fn () => $this->inventory->waste($this->bread, -1, $this->owner, 'x'))->toThrow(InvalidArgumentException::class)
        ->and(fn () => $this->inventory->count($this->bread, -1, $this->owner))->toThrow(InvalidArgumentException::class);
});

it('el insumo que deja de agotar devuelve sus productos', function (): void {
    $this->inventory->count($this->bread, 0, $this->owner);
    expect($this->burger->fresh()?->is_sold_out)->toBeTrue();

    $this->bread->update(['blocks_products' => false]);
    expect($this->burger->fresh()?->is_sold_out)->toBeFalse();
});

describe('panel', function (): void {
    beforeEach(function (): void {
        app(Tenant::class)->forget();
        Filament::setCurrentPanel('panel');
        $this->actingAs($this->owner);
    });

    it('lista existencias con aviso y registra entrada, merma y conteo (RF-016-07)', function (): void {
        $this->inventory->purchase($this->cheese, 500, $this->owner);

        expect(SupplyResource::getNavigationBadge())->toBe('1')
            ->and(SupplyResource::getNavigationBadgeColor())->toBe('danger')
            ->and(SupplyResource::getNavigationBadgeTooltip())->toBe('Insumos bajo el minimo');

        Livewire::test(ManageSupplies::class)
            ->assertCanSeeTableRecords([$this->bread, $this->cheese])
            ->assertSee('Bajo el minimo')
            ->filterTable('low')
            ->assertCanSeeTableRecords([$this->bread])
            ->assertCanNotSeeTableRecords([$this->cheese])
            ->resetTableFilters()
            ->callTableAction('purchase', $this->bread, ['quantity' => 12, 'supplier' => 'Panaderia', 'note' => ''])
            ->assertHasNoTableActionErrors()
            ->callTableAction('waste', $this->bread, ['quantity' => 2, 'reason' => 'Se cayo'])
            ->callTableAction('count', $this->bread, ['counted' => 9, 'note' => 'Viernes'])
            ->callTableAction('purchase', $this->bread, ['quantity' => 0])
            ->assertHasTableActionErrors(['quantity']);

        expect(fresh_stock($this->bread))->toBe(9)
            ->and(SupplyResource::getNavigationBadge())->toBeNull();

        Livewire::test(ManageSupplies::class)
            ->callAction('create', ['name' => 'Carne', 'unit' => 'g', 'min_stock' => 1000, 'blocks_products' => true, 'is_active' => true])
            ->assertHasNoActionErrors()
            ->callAction('create', ['name' => 'Carne', 'unit' => 'g', 'min_stock' => 0])
            ->assertHasActionErrors(['name']);
        $meat = Supply::query()->where('name', 'Carne')->sole();
        Livewire::test(ManageSupplies::class)
            ->assertTableActionVisible('delete', $meat)
            ->assertTableActionHidden('delete', $this->bread)
            ->callTableAction('delete', $meat);
        expect(Supply::query()->where('name', 'Carne')->exists())->toBeFalse();
    });

    it('el historial filtra por insumo, tipo y fechas y baja en CSV', function (): void {
        $this->inventory->purchase($this->bread, 10, $this->owner, '=HACK()');
        Carbon::setTestNow('2026-12-12 18:00:00');
        $this->inventory->waste($this->bread, 1, $this->owner, 'Merma');
        $this->inventory->purchase($this->cheese, 100, $this->owner);

        $component = Livewire::test(ListStockMovements::class)
            ->assertCanSeeTableRecords(StockMovement::query()->get())
            ->filterTable('supply_id', $this->cheese->id)
            ->assertCountTableRecords(1)
            ->resetTableFilters()
            ->filterTable('kind', 'waste')
            ->assertCountTableRecords(1)
            ->resetTableFilters()
            ->filterTable('dates', ['from' => '2026-12-12', 'until' => '2026-12-12'])
            ->assertCountTableRecords(2)
            ->resetTableFilters();

        $response = $component->callAction('csv');
        $response->assertFileDownloaded('inventario-2026-12-12.csv');

        ob_start();
        App\Support\Inventory\StockCsv::download(StockMovement::query()->orderBy('occurred_at'))->sendContent();
        $csv = (string) ob_get_clean();
        expect($csv)->toContain('Pan,Compra,10,und')
            ->and($csv)->toContain("'=HACK()")
            ->and($csv)->toContain('Merma');

        expect(StockMovementResource::canCreate())->toBeFalse()
            ->and(StockMovementResource::getUrl('index'))->toContain('stock-movements');
    });

    it('la receta del producto se edita en el panel y agota si falta el insumo', function (): void {
        $meat = Supply::factory()->for($this->merchant)->create(['name' => 'Carne', 'unit' => SupplyUnit::Gram]);

        Livewire::test(EditProduct::class, ['record' => $this->soda->id])
            ->set('data.recipeLines', [['supply_id' => $meat->id, 'quantity' => 150]])
            ->call('save')
            ->assertHasNoFormErrors();

        expect(RecipeLine::query()->where('product_id', $this->soda->id)->sole()->quantity)->toBe(150)
            ->and($this->soda->fresh()?->is_sold_out)->toBeTrue();
    });

    it('solo el comercio dueno ve y cambia su inventario', function (): void {
        $other = Supply::factory()->create();
        $movement = StockMovement::query()->withoutGlobalScopes()->create([
            'merchant_id' => $other->merchant_id, 'supply_id' => $other->id, 'kind' => 'purchase', 'quantity' => 1, 'occurred_at' => now(),
        ]);
        $supplies = new SupplyPolicy;
        $movements = new StockMovementPolicy;

        expect($supplies->view($this->owner, $other))->toBeFalse()
            ->and($supplies->update($this->owner, $other))->toBeFalse()
            ->and($supplies->delete($this->owner, $other))->toBeFalse()
            ->and($supplies->view($this->owner, $this->bread))->toBeTrue()
            ->and($supplies->viewAny($this->owner))->toBeTrue()
            ->and($supplies->create($this->owner))->toBeTrue()
            ->and($movements->view($this->owner, $movement))->toBeFalse()
            ->and($movements->viewAny($this->owner))->toBeTrue()
            ->and($movements->create($this->owner))->toBeFalse()
            ->and($movements->update($this->owner, $movement))->toBeFalse()
            ->and($movements->delete($this->owner, $movement))->toBeFalse();

        Livewire::test(ManageSupplies::class)->assertCanNotSeeTableRecords([$other]);
    });
});
