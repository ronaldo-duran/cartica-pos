<?php

declare(strict_types=1);

use App\Models\Register;
use App\Models\StaffMember;

/*
| Datos de la caja y hora del servidor (RF-001-09, RF-001-10).
*/

beforeEach(function (): void {
    $this->token = 'crt_'.str_repeat('b', 40);
    $this->register = Register::factory()->linkedWith($this->token)->create();
});

it('devuelve el comercio, la caja y las personas con su estado', function (): void {
    StaffMember::factory()->for($this->register->merchant)->create(['name' => 'Ana']);
    StaffMember::factory()->for($this->register->merchant)->inactive()->create(['name' => 'Beto']);

    $this->withToken($this->token)->getJson('/api/v1/bootstrap')
        ->assertOk()
        ->assertJsonPath('merchant.timezone', 'America/Bogota')
        ->assertJsonPath('register.id', $this->register->id)
        ->assertJsonCount(2, 'staff')
        ->assertJsonPath('staff.1.is_active', false)
        ->assertJsonMissingPath('token');
});

it('devuelve la hora del servidor y la version minima', function (): void {
    $this->freezeTime();

    $this->withToken($this->token)->getJson('/api/v1/ping')
        ->assertOk()
        ->assertExactJson([
            'server_time' => now()->toIso8601ZuluString(),
            'min_app_version' => '0.1.0',
        ]);
});

it('anota cuando se vio la caja por ultima vez, sin escribir en cada peticion', function (): void {
    $this->withToken($this->token)->getJson('/api/v1/ping')->assertOk();
    $first = $this->register->refresh()->last_seen_at;

    $this->travel(10)->seconds();
    $this->withToken($this->token)->getJson('/api/v1/ping')->assertOk();
    expect($this->register->refresh()->last_seen_at->equalTo($first))->toBeTrue();

    $this->travel(2)->minutes();
    $this->withToken($this->token)->getJson('/api/v1/ping')->assertOk();
    expect($this->register->refresh()->last_seen_at->gt($first))->toBeTrue();
});
