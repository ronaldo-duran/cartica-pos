<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
| Fotos de producto y logo del comercio: se suben en el POS y viajan a
| Cartica (PA-002-01, spec 008). La caja no las usa.
*/
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('products', function (Blueprint $table): void {
            $table->string('photo_path', 120)->nullable();
        });

        Schema::table('merchants', function (Blueprint $table): void {
            $table->string('logo_path', 120)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('products', function (Blueprint $table): void {
            $table->dropColumn('photo_path');
        });

        Schema::table('merchants', function (Blueprint $table): void {
            $table->dropColumn('logo_path');
        });
    }
};
