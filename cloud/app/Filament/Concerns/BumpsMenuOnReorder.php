<?php

declare(strict_types=1);

namespace App\Filament\Concerns;

use App\Support\Menu\MenuVersion;
use App\Support\Tenancy\Tenant;

/**
 * Reordenar arrastrando actualiza las posiciones con una consulta, sin
 * eventos de modelo; aqui se sube la version de la carta igual (RF-002-05).
 */
trait BumpsMenuOnReorder
{
    /**
     * @param  array<int|string>  $order
     */
    public function reorderTable(array $order, int|string|null $draggedRecordKey = null): void
    {
        parent::reorderTable($order, $draggedRecordKey);

        MenuVersion::bump(app(Tenant::class)->merchantId());
    }
}
