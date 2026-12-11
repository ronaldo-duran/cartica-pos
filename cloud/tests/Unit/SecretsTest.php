<?php

declare(strict_types=1);

use App\Support\Registers\Secrets;

it('genera tokens con prefijo y 40 caracteres', function (): void {
    $token = Secrets::newToken();

    expect($token)->toStartWith('crt_')->toHaveLength(44)
        ->and(Secrets::newToken())->not->toBe($token);
});

it('genera codigos de 8 caracteres sin los ambiguos', function (): void {
    foreach (range(1, 200) as $ignored) {
        expect(Secrets::newLinkCode())->toMatch('/^[ABCDEFGHJKMNPQRSTUVWXYZ2-9]{8}$/');
    }
});

it('normaliza el codigo como lo escribe la gente', function (): void {
    expect(Secrets::normalizeCode(' abcd-efgh '))->toBe('ABCDEFGH');
});

it('guarda solo el sha256', function (): void {
    expect(Secrets::hash('x'))->toBe(hash('sha256', 'x'))->toHaveLength(64);
});
