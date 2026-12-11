<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * Pedidos, items y pagos (spec 003), proyectados desde los eventos de la
 * caja. Dinero en pesos enteros.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('orders', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('register_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('shift_id')->nullable()->constrained()->nullOnDelete();
            $table->string('number', 16);
            $table->unsignedInteger('sequence');
            $table->string('kind', 16);
            $table->string('table_label', 20)->nullable();
            $table->string('customer_name', 80)->nullable();
            $table->string('customer_phone', 20)->nullable();
            $table->string('customer_address', 160)->nullable();
            $table->unsignedInteger('delivery_fee')->default(0);
            $table->unsignedInteger('discount')->default(0);
            $table->string('discount_reason', 120)->nullable();
            $table->string('status', 16);
            $table->unsignedInteger('total')->nullable();
            $table->foreignUlid('created_by')->nullable()->constrained('staff_members')->nullOnDelete();
            $table->timestamp('created_at');
            $table->timestamp('paid_at')->nullable();
            $table->timestamp('voided_at')->nullable();
            $table->string('void_reason', 120)->nullable();

            $table->unique(['register_id', 'sequence']);
            $table->index(['merchant_id', 'created_at']);
            $table->index(['merchant_id', 'status']);
        });

        Schema::create('order_items', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('order_id')->constrained()->cascadeOnDelete();
            $table->unsignedSmallInteger('batch');
            // Sin llave foranea: el producto puede borrarse de la carta y el
            // item conserva nombre y precio del momento.
            $table->ulid('product_id');
            $table->string('name', 120);
            $table->unsignedInteger('unit_price');
            $table->unsignedSmallInteger('quantity');
            $table->json('modifiers');
            $table->unsignedInteger('line_total');
            $table->string('note', 120)->nullable();
            $table->ulid('station_id')->nullable();
            $table->timestamp('sent_at')->nullable();
            $table->timestamp('removed_at')->nullable();
            $table->string('removed_reason', 120)->nullable();
            $table->foreignUlid('removed_by')->nullable()->constrained('staff_members')->nullOnDelete();

            $table->index(['merchant_id', 'product_id']);
        });

        Schema::create('payments', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->foreignUlid('merchant_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('order_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('shift_id')->constrained()->cascadeOnDelete();
            $table->string('method', 16);
            $table->unsignedInteger('amount');
            $table->timestamp('paid_at');

            $table->index(['shift_id', 'method']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('payments');
        Schema::dropIfExists('order_items');
        Schema::dropIfExists('orders');
    }
};
