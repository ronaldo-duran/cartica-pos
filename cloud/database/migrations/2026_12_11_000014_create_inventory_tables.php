<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
| Inventario basico (spec 016): insumos, recetas y movimientos. La
| existencia es la suma de los movimientos; un movimiento no se edita.
*/
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('supplies', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->string('name', 80);
            $table->string('unit', 10);
            $table->unsignedInteger('min_stock')->default(0);
            $table->boolean('blocks_products')->default(true);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->unique(['merchant_id', 'name']);
        });

        Schema::create('recipe_lines', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('supply_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('product_id')->nullable()->constrained()->cascadeOnDelete();
            $table->foreignUlid('modifier_option_id')->nullable()->constrained()->cascadeOnDelete();
            $table->unsignedInteger('quantity');
            $table->timestamps();
            $table->unique(['product_id', 'supply_id']);
            $table->unique(['modifier_option_id', 'supply_id']);
        });

        Schema::create('stock_movements', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('supply_id')->constrained()->restrictOnDelete();
            $table->string('kind', 20);
            $table->integer('quantity');
            $table->foreignUlid('order_id')->nullable()->constrained()->nullOnDelete();
            $table->string('supplier', 80)->nullable();
            $table->string('note', 160)->nullable();
            $table->foreignUlid('user_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('occurred_at');
            $table->timestamp('created_at')->nullable();
            $table->index(['supply_id', 'occurred_at']);
            $table->index(['merchant_id', 'occurred_at']);
        });

        Schema::table('products', function (Blueprint $table): void {
            $table->boolean('sold_out_by_stock')->default(false);
        });

        Schema::table('orders', function (Blueprint $table): void {
            $table->timestamp('stock_applied_at')->nullable();
            $table->timestamp('stock_reversed_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table): void {
            $table->dropColumn(['stock_applied_at', 'stock_reversed_at']);
        });
        Schema::table('products', function (Blueprint $table): void {
            $table->dropColumn('sold_out_by_stock');
        });
        Schema::dropIfExists('stock_movements');
        Schema::dropIfExists('recipe_lines');
        Schema::dropIfExists('supplies');
    }
};
