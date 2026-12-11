<?php

declare(strict_types=1);

it('responde en la ruta de salud', function (): void {
    $this->get('/up')->assertOk();
});

it('manda la raiz al panel', function (): void {
    $this->get('/')->assertRedirect('/panel');
});

it('conecta con la base y corre las migraciones', function (): void {
    expect(Illuminate\Support\Facades\Schema::hasTable('users'))->toBeTrue();
});
