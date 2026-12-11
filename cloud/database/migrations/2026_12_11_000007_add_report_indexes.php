<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * Indices para los reportes del dueno (spec 007, RNF-007-01): pedidos por
 * hora de cobro y eventos de control por hora.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table): void {
            $table->index(['merchant_id', 'paid_at']);
        });

        Schema::table('register_events', function (Blueprint $table): void {
            $table->index(['merchant_id', 'type', 'occurred_at']);
        });

        Schema::table('shifts', function (Blueprint $table): void {
            $table->index(['merchant_id', 'closed_at']);
        });
    }

    public function down(): void
    {
        Schema::table('shifts', function (Blueprint $table): void {
            $table->dropIndex(['merchant_id', 'closed_at']);
        });

        Schema::table('register_events', function (Blueprint $table): void {
            $table->dropIndex(['merchant_id', 'type', 'occurred_at']);
        });

        Schema::table('orders', function (Blueprint $table): void {
            $table->dropIndex(['merchant_id', 'paid_at']);
        });
    }
};
