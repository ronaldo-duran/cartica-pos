<?php

declare(strict_types=1);

/*
| Reglas de arquitectura de la nube. Las que vigilan la constitucion (ventas
| inmutables, aislamiento por comercio) se suman con la spec 001.
*/

arch('nada de depuracion olvidada')
    ->expect(['dd', 'dump', 'ray', 'var_dump', 'print_r'])
    ->not->toBeUsed();

arch('env() solo se usa en config')
    ->expect('env')
    ->toOnlyBeUsedIn('config');

arch('los modelos extienden Eloquent')
    ->expect('App\Models')
    ->classes()
    ->toExtend('Illuminate\Database\Eloquent\Model')
    ->ignoring(['App\Models\Concerns', 'App\Models\Scopes']);

arch('los controladores de la API son finales y delgados')
    ->expect('App\Http\Api\V1\Controllers')
    ->toBeFinal()
    ->not->toUse('Illuminate\Support\Facades\DB');

arch('la publicacion en Cartica va en cola, nunca dentro de una peticion (RNF-008-02)')
    ->expect('App\Support\Cartica\CarticaClient')
    ->toOnlyBeUsedIn([
        'App\Jobs',
        'App\Support\Cartica',
        // Conectar, traer la carta y desconectar esperan la respuesta a proposito.
        'App\Filament\Pages\Cartica',
    ]);

arch('los trabajos de Cartica no corren en la peticion')
    ->expect(['App\Jobs\PublishMenuToCartica', 'App\Jobs\PublishAvailabilityToCartica'])
    ->toImplement('Illuminate\Contracts\Queue\ShouldQueue');
