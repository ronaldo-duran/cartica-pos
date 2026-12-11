<?php

declare(strict_types=1);

it('pone las cabeceras de seguridad en la API', function (): void {
    $this->getJson('/api/v1/ping')
        ->assertHeader('X-Content-Type-Options', 'nosniff')
        ->assertHeader('X-Frame-Options', 'DENY')
        ->assertHeader('Content-Security-Policy', "default-src 'none'; frame-ancestors 'none'; base-uri 'none'");
});

it('pone las cabeceras de seguridad en el panel', function (): void {
    $response = $this->get('/panel/login')->assertOk();

    expect($response->headers->get('Content-Security-Policy'))->toContain("frame-ancestors 'none'")
        ->and($response->headers->get('Referrer-Policy'))->toBe('strict-origin-when-cross-origin');
});

it('manda HSTS solo si esta activado y la conexion es segura', function (): void {
    config(['security.hsts' => true]);

    $this->get('https://localhost/up')->assertHeader('Strict-Transport-Security');
    $this->get('http://localhost/up')->assertHeaderMissing('Strict-Transport-Security');
});
