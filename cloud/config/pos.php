<?php

declare(strict_types=1);

return [

    /*
     * Minutos que vive un codigo de vinculacion (RF-001-08).
     */
    'link_code_ttl_minutes' => 15,

    /*
     * Zona de presentacion si el comercio no tiene una.
     */
    'default_timezone' => 'America/Bogota',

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

    /*
     * Versiones del esquema de eventos que la nube entiende (RF-004-09).
     */
    'event_schema_versions' => [1],

    /*
     * Eventos por lote (RF-004-03).
     */
    'events_per_batch' => 100,

    /*
     * Si el reloj de la caja se aleja mas que esto del de la nube, sus
     * eventos quedan marcados para revision (RF-004-05).
     */
    'max_clock_skew_seconds' => 600,

    /*
     * Horas sin sincronizar para que una caja salga como atrasada
     * (RF-004-08).
     */
    'stale_after_hours' => 24,

    /*
     * Correo del equipo que recibe los avisos de error de la nube
     * (RF-010-05). Vacio no avisa.
     */
    'alerts_email' => env('POS_ALERTS_EMAIL', ''),

];
