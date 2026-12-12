<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
| Plano del restaurante: salones, mesas y elementos fijos (spec 017).
| Medidas en celdas de la cuadricula.
*/
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('dining_areas', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->string('name', 60);
            $table->unsignedSmallInteger('position')->default(0);
            $table->unsignedSmallInteger('width');
            $table->unsignedSmallInteger('height');
            $table->timestamps();
        });

        Schema::create('dining_tables', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('dining_area_id')->constrained()->cascadeOnDelete();
            $table->string('name', 20);
            $table->unsignedSmallInteger('seats')->default(4);
            $table->string('shape', 12);
            $table->unsignedSmallInteger('x');
            $table->unsignedSmallInteger('y');
            $table->unsignedSmallInteger('width');
            $table->unsignedSmallInteger('height');
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->unique(['merchant_id', 'name']);
        });

        Schema::create('floor_elements', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('dining_area_id')->constrained()->cascadeOnDelete();
            $table->string('kind', 12);
            $table->string('label', 30)->nullable();
            $table->unsignedSmallInteger('x');
            $table->unsignedSmallInteger('y');
            $table->unsignedSmallInteger('width');
            $table->unsignedSmallInteger('height');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('floor_elements');
        Schema::dropIfExists('dining_tables');
        Schema::dropIfExists('dining_areas');
    }
};
