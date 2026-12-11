<?php

declare(strict_types=1);

use App\Models\Product;
use App\Models\StaffMember;
use Database\Seeders\DatabaseSeeder;

it('siembra un comercio de demostracion con carta', function (): void {
    $this->seed(DatabaseSeeder::class);

    expect(Product::query()->count())->toBe(6)
        ->and(StaffMember::query()->count())->toBe(3);
});
