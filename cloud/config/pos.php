<?php

declare(strict_types=1);

return [

    /*
     * Minutos que vive un codigo de vinculacion (RF-001-08).
     */
    'link_code_ttl_minutes' => 15,

    /*
     * Version minima de la app que la nube acepta. `GET /api/v1/ping` la
     * devuelve para que la caja avise que debe actualizarse (spec 009).
     */
    'min_app_version' => env('POS_MIN_APP_VERSION', '0.1.0'),

    /*
     * Cada cuanto se guarda `last_seen_at` de una caja, en segundos, para no
     * escribir en cada peticion.
     */
    'last_seen_every_seconds' => 60,

];
