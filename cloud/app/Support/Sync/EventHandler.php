<?php

declare(strict_types=1);

namespace App\Support\Sync;

use App\Models\RegisterEvent;

/**
 * Aplica un tipo de evento en la nube (spec 004). Cada spec que agrega un
 * evento agrega su manejador y lo registra en `EventHandlers`.
 */
interface EventHandler
{
    /**
     * Reglas de validacion de `payload`, con llaves relativas a el.
     *
     * @return array<string, mixed>
     */
    public function rules(): array;

    /**
     * Corre dentro de la transaccion que guarda el evento. Si lanza
     * `RejectEvent`, el evento no se guarda y vuelve como rechazado.
     */
    public function handle(RegisterEvent $event): void;
}
