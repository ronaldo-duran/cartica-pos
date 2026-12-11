<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\StaffRole;
use App\Models\Merchant;
use App\Models\Register;
use App\Models\StaffMember;
use App\Models\User;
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

        User::factory()->create([
            'merchant_id' => $merchant->id,
            'name' => 'Dueno de demostracion',
            'email' => 'demo@cartica-pos.test',
        ]);

        foreach ([['Dueno', StaffRole::Owner, '1111'], ['Cajero', StaffRole::Cashier, '2222'], ['Cocina', StaffRole::Kitchen, '3333']] as [$name, $role, $pin]) {
            StaffMember::factory()->for($merchant)->role($role)->pin($pin)->create(['name' => $name]);
        }

        Register::factory()->for($merchant)->create(['name' => 'Caja principal', 'prefix' => 'C1']);
    }
}
