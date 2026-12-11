<?php

declare(strict_types=1);

namespace App\Jobs;

use App\Models\CarticaConnection;
use App\Support\Cartica\CarticaClient;
use App\Support\Cartica\CarticaException;
use App\Support\Cartica\CarticaMenu;
use Illuminate\Contracts\Queue\ShouldBeUniqueUntilProcessing;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Throwable;

/**
 * Publica la carta completa en Cartica (RF-008-03). Si Cartica falla,
 * reintenta con espera creciente (RF-008-06, CA-008-02). Uno por comercio a
 * la vez: varios cambios seguidos salen en una sola publicacion.
 */
final class PublishMenuToCartica implements ShouldBeUniqueUntilProcessing, ShouldQueue
{
    use Queueable;

    public int $tries = 10;

    public function __construct(public readonly string $merchantId, public readonly bool $force = false) {}

    public function uniqueId(): string
    {
        return $this->merchantId;
    }

    /**
     * @return list<int>
     */
    public function backoff(): array
    {
        return [10, 30, 60, 120, 300, 600, 900, 1800, 3600];
    }

    public function handle(): void
    {
        $connection = CarticaConnection::query()->withoutGlobalScopes()->where('merchant_id', $this->merchantId)->first();

        if ($connection === null) {
            return;
        }

        $menu = CarticaMenu::payload($this->merchantId);

        if (! $this->force && $connection->published_version !== null && $connection->published_version >= $menu['version']) {
            return;
        }

        try {
            (new CarticaClient($connection->token))->publishMenu($menu);
        } catch (CarticaException $e) {
            $connection->failed($e->getMessage());
            if ($e->retry) {
                throw $e;
            }
            $this->fail($e);

            return;
        }

        $connection->forceFill([
            'published_version' => $menu['version'],
            'published_at' => now(),
            'last_error' => null,
            'last_error_at' => null,
        ])->save();
    }

    public function failed(?Throwable $e): void
    {
        CarticaConnection::query()->withoutGlobalScopes()->where('merchant_id', $this->merchantId)->first()
            ?->failed($e instanceof CarticaException ? $e->getMessage() : 'No se pudo publicar en Cartica.');
    }
}
