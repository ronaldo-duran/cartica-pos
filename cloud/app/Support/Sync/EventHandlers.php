<?php

declare(strict_types=1);

namespace App\Support\Sync;

use App\Support\Sync\Handlers\BillRequested;
use App\Support\Sync\Handlers\CashMoved;
use App\Support\Sync\Handlers\DiscountApplied;
use App\Support\Sync\Handlers\ItemAdded;
use App\Support\Sync\Handlers\ItemRemoved;
use App\Support\Sync\Handlers\OrderCarriedOver;
use App\Support\Sync\Handlers\OrderCreated;
use App\Support\Sync\Handlers\OrderPaid;
use App\Support\Sync\Handlers\OrderSent;
use App\Support\Sync\Handlers\OrderVoided;
use App\Support\Sync\Handlers\ProductAvailabilityChanged;
use App\Support\Sync\Handlers\ShiftClosed;
use App\Support\Sync\Handlers\ShiftOpened;
use App\Support\Sync\Handlers\TableChanged;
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
        'order.created' => OrderCreated::class,
        'order.item_added' => ItemAdded::class,
        'order.item_removed' => ItemRemoved::class,
        'order.sent' => OrderSent::class,
        'order.discount_applied' => DiscountApplied::class,
        'order.paid' => OrderPaid::class,
        'order.voided' => OrderVoided::class,
        'order.carried_over' => OrderCarriedOver::class,
        'order.bill_requested' => BillRequested::class,
        'order.table_changed' => TableChanged::class,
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
