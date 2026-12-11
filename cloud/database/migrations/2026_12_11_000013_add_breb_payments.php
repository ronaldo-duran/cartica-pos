<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Cobro con Bre-B confirmado por SMS (spec 014). Del SMS solo se guarda el
 * remitente, la hora y los ultimos 4 caracteres de la referencia
 * (RNF-014-01); el valor es el del pago.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('payments', function (Blueprint $table): void {
            $table->string('confirmation', 8)->nullable()->after('amount');
            $table->string('sms_sender', 20)->nullable()->after('confirmation');
            $table->timestamp('sms_received_at')->nullable()->after('sms_sender');
            $table->string('sms_reference', 4)->nullable()->after('sms_received_at');
        });

        Schema::table('merchants', function (Blueprint $table): void {
            $table->string('breb_key', 80)->nullable();
            $table->string('breb_qr_path')->nullable();
            $table->json('breb_senders')->nullable();
            $table->string('breb_phrase', 80)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('payments', function (Blueprint $table): void {
            $table->dropColumn(['confirmation', 'sms_sender', 'sms_received_at', 'sms_reference']);
        });

        Schema::table('merchants', function (Blueprint $table): void {
            $table->dropColumn(['breb_key', 'breb_qr_path', 'breb_senders', 'breb_phrase']);
        });
    }
};
