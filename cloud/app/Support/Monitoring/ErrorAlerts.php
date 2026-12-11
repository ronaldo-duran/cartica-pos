<?php

declare(strict_types=1);

namespace App\Support\Monitoring;

use App\Notifications\ErrorAlert;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Notification;
use Throwable;

/**
 * Avisa al equipo por correo cuando la nube registra un error (RF-010-05).
 *
 * El aviso lleva la clase, el archivo, la linea y la ruta, nunca el mensaje
 * de la excepcion ni los datos de la peticion: ahi pueden ir nombres,
 * telefonos o direcciones de clientes. El detalle queda en el log del
 * servidor. Un mismo error avisa una vez cada 10 minutos.
 */
final class ErrorAlerts
{
    public const int QUIET_SECONDS = 600;

    public static function report(Throwable $e): void
    {
        $to = config('pos.alerts_email');
        if (! is_string($to) || $to === '') {
            return;
        }

        $where = str_replace(base_path().DIRECTORY_SEPARATOR, '', $e->getFile()).':'.$e->getLine();
        if (! Cache::add('error-alert:'.sha1($e::class.$where), true, self::QUIET_SECONDS)) {
            return;
        }

        $request = request();
        $route = $request->route();
        $context = $route === null ? 'consola o cola' : $request->method().' '.($route->getName() ?? $route->uri());

        try {
            Notification::route('mail', $to)->notify(new ErrorAlert(
                $e::class,
                $where,
                $context,
                now()->toIso8601ZuluString(),
            ));
        } catch (Throwable) {
            // Si el correo tambien falla, el log ya tiene el error.
        }
    }
}
