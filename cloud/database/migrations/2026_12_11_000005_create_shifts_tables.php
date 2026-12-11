<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * Turnos y movimientos de efectivo (spec 006), proyectados desde los
 * eventos de la caja. Los ULID los crea la caja.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('shifts', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('register_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('opened_by')->nullable()->constrained('staff_members')->nullOnDelete();
            $table->timestamp('opened_at');
            $table->unsignedInteger('opening_cash');
            $table->foreignUlid('closed_by')->nullable()->constrained('staff_members')->nullOnDelete();
            $table->timestamp('closed_at')->nullable();
            // Lo contado por medio de pago. El esperado se calcula de los
            // eventos (RNF-006-01).
            $table->json('counted')->nullable();

            $table->index(['merchant_id', 'opened_at']);
        });

        Schema::create('cash_movements', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('shift_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('staff_member_id')->nullable()->constrained()->nullOnDelete();
            $table->string('direction', 8);
            $table->unsignedInteger('amount');
            $table->string('reason', 120);
            $table->timestamp('occurred_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('cash_movements');
        Schema::dropIfExists('shifts');
    }
};
