<?php

declare(strict_types=1);

return [

    /*
     * Version vigente de los terminos y de la politica de datos. Se sube cada
     * vez que cambia el texto. Borrador hasta que lo revise un abogado
     * (spec 010, RF-010-06).
     */
    'version' => '2026-12-11.2',

    /*
     * Canal de atencion de titulares y de soporte (Ley 1581). Vacio muestra
     * "el correo de soporte del panel".
     */
    'contact_email' => env('LEGAL_CONTACT_EMAIL', ''),

];
