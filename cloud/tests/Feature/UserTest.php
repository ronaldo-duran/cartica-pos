<?php

declare(strict_types=1);

use App\Models\User;
use Illuminate\Support\Facades\Hash;

it('guarda la contrasena con hash y la oculta al serializar', function (): void {
    $user = User::factory()->create(['password' => 'secreto-de-prueba']);

    expect(Hash::check('secreto-de-prueba', $user->password))->toBeTrue()
        ->and($user->toArray())->not->toHaveKey('password')
        ->and($user->email_verified_at)->toBeInstanceOf(DateTimeInterface::class);
});
