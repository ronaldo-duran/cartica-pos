<?php

declare(strict_types=1);

namespace App\Support\Sync;

/**
 * Nombre en espanol de cada tipo de evento, para el panel.
 */
final class EventLabels
{
    private const array LABELS = [
        'product.availability_changed' => 'Agotado cambiado',
        'shift.opened' => 'Turno abierto',
        'cash.moved' => 'Movimiento de efectivo',
        'shift.closed' => 'Turno cerrado',
    ];

    public static function for(?string $type): string
    {
        return self::LABELS[$type ?? ''] ?? ($type ?? 'Desconocido');
    }
}
