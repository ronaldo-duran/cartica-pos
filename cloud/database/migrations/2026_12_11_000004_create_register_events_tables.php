<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * Eventos que suben las cajas (spec 004, ADR 0002). Solo se agregan: nunca
 * se editan ni se borran.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('register_events', function (Blueprint $table): void {
            // El ULID lo crea la caja: es la llave de idempotencia (RF-004-04).
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('register_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('staff_member_id')->nullable()->constrained()->nullOnDelete();
            $table->string('type', 64);
            $table->unsignedSmallInteger('schema_version');
            // Hora de la caja, tal como la mando (RF-004-05).
            $table->timestamp('occurred_at');
            $table->timestamp('received_at');
            // Reloj de la caja menos reloj de la nube al subir el lote.
            $table->integer('clock_skew_seconds')->default(0);
            $table->boolean('needs_review')->default(false);
            $table->json('payload');

            $table->index(['merchant_id', 'type']);
            $table->index(['register_id', 'id']);
        });

        Schema::create('rejected_events', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('register_id')->constrained()->cascadeOnDelete();
            // Puede venir mal formado: se guarda como texto.
            $table->string('event_id', 64);
            $table->string('type', 64)->nullable();
            $table->string('error', 255);
            $table->json('raw');
            $table->timestamps();

            $table->unique(['register_id', 'event_id']);
        });

        Schema::table('registers', function (Blueprint $table): void {
            $table->timestamp('last_synced_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('registers', function (Blueprint $table): void {
            $table->dropColumn('last_synced_at');
        });
        Schema::dropIfExists('rejected_events');
        Schema::dropIfExists('register_events');
    }
};
