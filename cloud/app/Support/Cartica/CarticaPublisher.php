<?php

declare(strict_types=1);

namespace App\Support\Cartica;

use App\Jobs\PublishAvailabilityToCartica;
use App\Jobs\PublishMenuToCartica;
use App\Models\CarticaConnection;
use App\Models\Product;

/**
 * Pone en cola la publicacion en Cartica cuando cambia la carta o un agotado
 * (RNF-008-02). Nunca llama a Cartica dentro de la peticion.
 */
final class CarticaPublisher
{
    /** Espera antes de publicar, para juntar varios cambios seguidos. */
    public const int DEBOUNCE_SECONDS = 10;

    public static function menuChanged(string $merchantId): void
    {
        if (! self::publishing($merchantId)) {
            return;
        }

        PublishMenuToCartica::dispatch($merchantId)
            ->delay(now()->addSeconds(self::DEBOUNCE_SECONDS))
            ->afterCommit();
    }

    public static function availabilityChanged(Product $product): void
    {
        if (! self::publishing($product->merchant_id)) {
            return;
        }

        PublishAvailabilityToCartica::dispatch(
            $product->merchant_id,
            $product->id,
            $product->is_sold_out,
            ($product->sold_out_changed_at ?? now())->toIso8601ZuluString(),
        )->afterCommit();
    }

    /**
     * Conectado y con la primera publicacion ya confirmada por el dueno
     * (RF-008-02).
     */
    private static function publishing(string $merchantId): bool
    {
        return CarticaConnection::query()->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->whereNotNull('published_version')
            ->exists();
    }
}
