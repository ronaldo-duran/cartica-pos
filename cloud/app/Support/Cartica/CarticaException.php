<?php

declare(strict_types=1);

namespace App\Support\Cartica;

use RuntimeException;

/**
 * Cartica no respondio como se esperaba. El mensaje es para el dueno y nunca
 * lleva el token.
 */
final class CarticaException extends RuntimeException
{
    public function __construct(string $message, public readonly bool $retry = true)
    {
        parent::__construct($message);
    }
}
