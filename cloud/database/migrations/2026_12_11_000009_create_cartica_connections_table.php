<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * Conexion de un comercio del POS con su comercio de Cartica (spec 008).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cartica_connections', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->unique()->constrained()->cascadeOnDelete();
            // Cifrado con la llave de la app (RNF-008-01).
            $table->text('token');
            $table->string('cartica_merchant_id', 40);
            $table->string('cartica_name', 120);
            $table->string('menu_url', 255)->nullable();
            $table->unsignedSmallInteger('product_limit')->nullable();
            $table->unsignedInteger('published_version')->nullable();
            $table->timestamp('published_at')->nullable();
            $table->string('last_error', 255)->nullable();
            $table->timestamp('last_error_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('cartica_connections');
    }
};
