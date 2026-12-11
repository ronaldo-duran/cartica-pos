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
        'order.created' => 'Pedido creado',
        'order.item_added' => 'Item agregado',
        'order.item_removed' => 'Item quitado',
        'order.sent' => 'Enviado a cocina',
        'order.discount_applied' => 'Descuento',
        'order.paid' => 'Pedido cobrado',
        'order.voided' => 'Pedido anulado',
        'order.carried_over' => 'Pasado al siguiente turno',
        'order.bill_requested' => 'Cuenta pedida',
        'order.table_changed' => 'Cambio de mesa',
    ];

    public static function for(?string $type): string
    {
        return self::LABELS[$type ?? ''] ?? ($type ?? 'Desconocido');
    }
}
