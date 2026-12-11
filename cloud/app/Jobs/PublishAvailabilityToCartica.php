<?php

declare(strict_types=1);

namespace App\Jobs;

use App\Models\CarticaConnection;
use App\Support\Cartica\CarticaClient;
use App\Support\Cartica\CarticaException;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

/**
 * Un agotado o disponible sale al instante hacia Cartica (RF-008-04,
 * CA-008-01). Cartica ignora un cambio mas viejo que el que ya tiene.
 */
final class PublishAvailabilityToCartica implements ShouldQueue
{
    use Queueable;

    public int $tries = 6;

    public function __construct(
        public readonly string $merchantId,
        public readonly string $productId,
        public readonly bool $soldOut,
        public readonly string $changedAt,
    ) {}

    /**
     * @return list<int>
     */
    public function backoff(): array
    {
        return [5, 15, 30, 60, 120];
    }

    public function handle(): void
    {
        $connection = CarticaConnection::query()->withoutGlobalScopes()->where('merchant_id', $this->merchantId)->first();

        if ($connection === null || $connection->published_version === null) {
            return;
        }

        try {
            (new CarticaClient($connection->token))->publishAvailability($this->productId, $this->soldOut, $this->changedAt);
        } catch (CarticaException $e) {
            $connection->failed($e->getMessage());
            if ($e->retry) {
                throw $e;
            }
            $this->fail($e);
        }
    }
}
