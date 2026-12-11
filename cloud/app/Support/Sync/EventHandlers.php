<?php

declare(strict_types=1);

namespace App\Support\Sync;

use App\Support\Sync\Handlers\CashMoved;
use App\Support\Sync\Handlers\ProductAvailabilityChanged;
use App\Support\Sync\Handlers\ShiftClosed;
use App\Support\Sync\Handlers\ShiftOpened;
use Illuminate\Contracts\Container\Container;

/**
 * Tipos de evento que la nube entiende y quien los aplica.
 */
final readonly class EventHandlers
{
    /**
     * @var array<string, class-string<EventHandler>>
     */
    private const array HANDLERS = [
        'product.availability_changed' => ProductAvailabilityChanged::class,
        'shift.opened' => ShiftOpened::class,
        'cash.moved' => CashMoved::class,
        'shift.closed' => ShiftClosed::class,
    ];

    public function __construct(private Container $container) {}

    public function for(string $type): ?EventHandler
    {
        $class = self::HANDLERS[$type] ?? null;

        if ($class === null) {
            return null;
        }

        return $this->container->make($class);
    }

    /**
     * @return list<string>
     */
    public static function types(): array
    {
        return array_keys(self::HANDLERS);
    }
}
