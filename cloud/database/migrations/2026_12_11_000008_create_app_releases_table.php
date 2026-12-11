<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * Versiones publicadas de la app de caja (spec 009). Son de toda la
 * plataforma, no de un comercio.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('app_releases', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('platform', 16);
            $table->string('version', 20);
            // Las cajas por debajo de esta version deben actualizar.
            $table->string('min_version', 20);
            $table->string('path', 255);
            $table->string('file_name', 120);
            $table->char('sha256', 64);
            $table->unsignedBigInteger('size');
            $table->string('notes', 500)->nullable();
            $table->timestamp('published_at');

            $table->unique(['platform', 'version']);
            $table->index(['platform', 'published_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('app_releases');
    }
};
