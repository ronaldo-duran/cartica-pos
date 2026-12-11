<?php

declare(strict_types=1);

return [

    'hsts' => (bool) env('SECURITY_HSTS', false),

    'csp' => [
        // La API solo devuelve JSON: nada se ejecuta ni se incrusta.
        'api' => "default-src 'none'; frame-ancestors 'none'; base-uri 'none'",

        // Filament imprime scripts en linea y Alpine evalua expresiones, asi
        // que el panel necesita 'unsafe-inline' y 'unsafe-eval' (mismo motivo
        // que el ADR 0005 de Cartica). Todo lo demas queda en el propio
        // dominio.
        'panel' => "default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval'; "
            ."style-src 'self' 'unsafe-inline' https://fonts.bunny.net; font-src 'self' data: https://fonts.bunny.net; "
            ."img-src 'self' data: blob:; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; "
            ."form-action 'self'; object-src 'none'",
    ],

    /*
     * Limites de peticiones por minuto (RNF-001-05). El panel trae los suyos
     * en entrada, registro y recuperacion (Filament, 5 por minuto).
     */
    'rate_limits' => [
        'register_link' => 5,
        'register_api' => 240,
        // Descargas de la app por IP (spec 009).
        'downloads' => 10,
    ],

];
