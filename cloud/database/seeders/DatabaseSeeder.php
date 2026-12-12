<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\StaffRole;
use App\Enums\SupplyUnit;
use App\Models\Category;
use App\Models\Merchant;
use App\Models\ModifierGroup;
use App\Models\ModifierOption;
use App\Models\Product;
use App\Models\RecipeLine;
use App\Models\Register;
use App\Models\StaffMember;
use App\Models\Station;
use App\Models\Supply;
use App\Models\User;
use App\Support\Floor\FloorLayout;
use App\Support\Inventory\Inventory;
use Illuminate\Database\Seeder;

/**
 * Datos de demostracion. Nada real: el repositorio es publico (ADR 0003).
 *
 * Panel: demo@cartica-pos.test con la contrasena de UserFactory.
 * PIN de caja: dueno 1111, cajero 2222, cocina 3333.
 */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $merchant = Merchant::factory()->create(['name' => 'Asadero de demostracion']);

        $owner = User::factory()->create([
            'merchant_id' => $merchant->id,
            'name' => 'Dueno de demostracion',
            'email' => 'demo@cartica-pos.test',
        ]);

        foreach ([['Dueno', StaffRole::Owner, '1111'], ['Cajero', StaffRole::Cashier, '2222'], ['Cocina', StaffRole::Kitchen, '3333']] as [$name, $role, $pin]) {
            StaffMember::factory()->for($merchant)->role($role)->pin($pin)->create(['name' => $name]);
        }

        Register::factory()->for($merchant)->create(['name' => 'Caja principal', 'prefix' => 'C1']);

        $this->seedMenu($merchant);
        $this->seedFloor($merchant);
        $this->seedInventory($merchant, $owner);
    }

    /**
     * Tres insumos con receta y una compra inicial (spec 016).
     */
    private function seedInventory(Merchant $merchant, User $owner): void
    {
        $inventory = app(Inventory::class);
        $supplies = [
            'Pollo' => [SupplyUnit::Gram, 3000, true, 12000, ['Pollo asado entero' => 1200, 'Medio pollo' => 600]],
            'Gaseosa 400 ml' => [SupplyUnit::Unit, 12, true, 24, ['Gaseosa 400 ml' => 1]],
            'Queso' => [SupplyUnit::Gram, 500, false, 2000, []],
        ];

        foreach ($supplies as $name => [$unit, $min, $blocks, $stock, $recipe]) {
            $supply = Supply::factory()->for($merchant)->create([
                'name' => $name,
                'unit' => $unit,
                'min_stock' => $min,
                'blocks_products' => $blocks,
            ]);

            foreach ($recipe as $product => $quantity) {
                RecipeLine::query()->create([
                    'merchant_id' => $merchant->id,
                    'supply_id' => $supply->id,
                    'product_id' => Product::query()->withoutGlobalScopes()->where('merchant_id', $merchant->id)->where('name', $product)->value('id'),
                    'quantity' => $quantity,
                ]);
            }

            $inventory->purchase($supply, $stock, $owner, 'Proveedor de demostracion');
        }

        RecipeLine::query()->create([
            'merchant_id' => $merchant->id,
            'supply_id' => Supply::query()->withoutGlobalScopes()->where('merchant_id', $merchant->id)->where('name', 'Queso')->value('id'),
            'modifier_option_id' => ModifierOption::query()->withoutGlobalScopes()->where('merchant_id', $merchant->id)->where('name', 'Queso')->value('id'),
            'quantity' => 30,
        ]);
    }

    /**
     * Un salon con barra y una terraza, para ver el plano (spec 017).
     */
    private function seedFloor(Merchant $merchant): void
    {
        $tables = [];
        foreach ([[1, 4], [5, 4], [9, 4], [1, 8], [5, 8], [9, 8]] as $i => [$x, $y]) {
            $tables[] = ['name' => (string) ($i + 1), 'seats' => 4, 'shape' => $i % 2 === 0 ? 'square' : 'round', 'x' => $x, 'y' => $y, 'width' => 2, 'height' => 2];
        }
        $tables[] = ['name' => '7', 'seats' => 8, 'shape' => 'rect', 'x' => 13, 'y' => 6, 'width' => 4, 'height' => 2];

        FloorLayout::save($merchant->id, ['areas' => [
            [
                'name' => 'Salon', 'width' => 20, 'height' => 12, 'tables' => $tables,
                'elements' => [
                    ['kind' => 'bar', 'label' => 'Barra', 'x' => 0, 'y' => 0, 'width' => 8, 'height' => 2],
                    ['kind' => 'kitchen', 'x' => 14, 'y' => 0, 'width' => 6, 'height' => 3],
                    ['kind' => 'door', 'x' => 9, 'y' => 11, 'width' => 3, 'height' => 1],
                    ['kind' => 'restroom', 'x' => 18, 'y' => 9, 'width' => 2, 'height' => 3],
                ],
            ],
            [
                'name' => 'Terraza', 'width' => 12, 'height' => 8,
                'tables' => [
                    ['name' => 'T1', 'seats' => 2, 'shape' => 'round', 'x' => 1, 'y' => 1, 'width' => 2, 'height' => 2],
                    ['name' => 'T2', 'seats' => 2, 'shape' => 'round', 'x' => 5, 'y' => 1, 'width' => 2, 'height' => 2],
                ],
                'elements' => [['kind' => 'plant', 'x' => 10, 'y' => 6, 'width' => 2, 'height' => 2]],
            ],
        ]]);
    }

    private function seedMenu(Merchant $merchant): void
    {
        $kitchen = Station::factory()->for($merchant)->create(['name' => 'Cocina']);
        $sauces = ModifierGroup::factory()->for($merchant)->withOptions(['Aji' => 0, 'Guacamole' => 1500, 'Queso' => 2000])
            ->create(['name' => 'Salsas', 'min_choices' => 0, 'max_choices' => 3]);

        $menu = [
            'Fritos' => [['Empanada', 2500, true], ['Papa rellena', 3500, true]],
            'Asados' => [['Pollo asado entero', 38000, true], ['Medio pollo', 21000, true]],
            'Bebidas' => [['Gaseosa 400 ml', 3500, false], ['Limonada natural', 5000, false]],
        ];

        $categoryPosition = 0;
        foreach ($menu as $categoryName => $products) {
            $category = Category::factory()->for($merchant)->create(['name' => $categoryName, 'position' => $categoryPosition++]);

            foreach ($products as $position => [$name, $price, $cooked]) {
                $product = Product::factory()->for($category)->create([
                    'name' => $name,
                    'price' => $price,
                    'position' => $position,
                    'station_id' => $cooked ? $kitchen->id : null,
                ]);

                if ($cooked) {
                    $product->modifierGroups()->attach($sauces->id);
                }
            }
        }
    }
}
