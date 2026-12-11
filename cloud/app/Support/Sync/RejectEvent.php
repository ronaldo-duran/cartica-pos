<?php

declare(strict_types=1);

namespace App\Support\Sync;

use RuntimeException;

/**
 * Un manejador no puede aplicar el evento. Vuelve a la caja como
 * `rejected` con este codigo (RF-004-06).
 */
final class RejectEvent extends RuntimeException
{
    public function __construct(public readonly string $error)
    {
        parent::__construct($error);
    }
}
