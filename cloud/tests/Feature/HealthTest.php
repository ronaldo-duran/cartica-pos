<?php

declare(strict_types=1);

it('responde en la ruta de salud', function (): void {
    $this->get('/up')->assertOk();
});

it('responde en la raiz', function (): void {
    $this->get('/')->assertOk();
});

it('conecta con la base y corre las migraciones', function (): void {
    expect(Illuminate\Support\Facades\Schema::hasTable('users'))->toBeTrue();
});
