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
    ];

    public static function for(?string $type): string
    {
        return self::LABELS[$type ?? ''] ?? ($type ?? 'Desconocido');
    }
}
