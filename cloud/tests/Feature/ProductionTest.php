<?php

declare(strict_types=1);

/*
| Lo publico que pide la puesta en produccion (spec 010).
*/

it('la guia de arranque es publica (RF-010-07)', function (): void {
    $this->get('/guia')
        ->assertOk()
        ->assertSee('Guia de arranque')
        ->assertSee(route('downloads.index'), false)
        ->assertSee('Codigo de vinculacion')
        ->assertSee('Abrir turno')
        ->assertSee('Si se va el internet');
});

it('la politica de datos explica que el POS es encargado de los datos de clientes (RF-010-06)', function (): void {
    config(['legal.contact_email' => 'datos@example.test']);

    $this->get(route('legal.show', 'privacy'))
        ->assertOk()
        ->assertSee('somos encargados')
        ->assertSee('nunca viajan a Cartica')
        ->assertSee('datos@example.test')
        ->assertSee('2026-12-11.2');

    $this->get(route('legal.show', 'terms'))
        ->assertOk()
        ->assertSee('no es una factura electronica')
        ->assertSee('datos@example.test');
});

it('sin correo de contacto remite al del panel', function (): void {
    $this->get(route('legal.show', 'privacy'))->assertSee('el correo de soporte que aparece en el panel');
});

it('/up responde para la vigilancia (RF-010-04)', function (): void {
    $this->get('/up')->assertOk();
});

it('los scripts de copia existen y son ejecutables (RF-010-03)', function (string $script): void {
    $path = base_path('../deploy/'.$script);

    expect(is_executable($path))->toBeTrue()
        ->and((string) file_get_contents($path))->toContain('set -euo pipefail');
})->with(['backup.sh', 'restore.sh', 'release.sh']);
