<?php

declare(strict_types=1);

use App\Notifications\ErrorAlert;
use App\Support\Monitoring\ErrorAlerts;
use Illuminate\Notifications\AnonymousNotifiable;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Route;

/*
| Avisos de error al equipo sin datos personales (spec 010, RF-010-05).
*/

beforeEach(function (): void {
    config(['pos.alerts_email' => 'equipo@example.test']);
    Notification::fake();
});

it('avisa con clase, lugar y ruta, sin el mensaje', function (): void {
    report(new RuntimeException('Cliente Marta 3001234567, Calle 5'));

    Notification::assertSentOnDemand(ErrorAlert::class, function (ErrorAlert $alert, array $channels, AnonymousNotifiable $notifiable): bool {
        $mail = implode("\n", $alert->toMail($notifiable)->introLines);

        return $notifiable->routes['mail'] === 'equipo@example.test'
            && $alert->exception === RuntimeException::class
            && str_starts_with($alert->where, 'tests/Feature/Monitoring/ErrorAlertsTest.php:')
            && $alert->context === 'consola o cola'
            && $channels === ['mail']
            && ! str_contains($mail, '3001234567')
            && ! str_contains($mail, 'Marta');
    });
});

it('el mismo error avisa una vez cada 10 minutos', function (): void {
    foreach (range(1, 3) as $ignored) {
        ErrorAlerts::report($e ??= new LogicException('x'));
    }
    Notification::assertSentOnDemandTimes(ErrorAlert::class, 1);

    $this->travel(11)->minutes();
    ErrorAlerts::report($e);
    Notification::assertSentOnDemandTimes(ErrorAlert::class, 2);
});

it('dice la ruta de la peticion sin la consulta', function (): void {
    Route::get('falla/{id}', fn () => throw new RuntimeException('boom'));
    Route::get('falla-con-nombre', fn () => throw new RuntimeException('boom'))->name('falla');

    $this->get('/falla/3001234567?telefono=3001234567')->assertServerError();
    $this->get('/falla-con-nombre')->assertServerError();

    Notification::assertSentOnDemand(ErrorAlert::class, fn (ErrorAlert $alert): bool => $alert->context === 'GET falla/{id}');
    Notification::assertSentOnDemand(ErrorAlert::class, fn (ErrorAlert $alert): bool => $alert->context === 'GET falla');
});

it('sin correo configurado no avisa', function (): void {
    config(['pos.alerts_email' => '']);

    report(new RuntimeException('x'));

    Notification::assertNothingSent();
});

it('si el correo falla no rompe nada', function (): void {
    Notification::shouldReceive('route')->andThrow(new RuntimeException('smtp caido'));

    ErrorAlerts::report(new RuntimeException('x'));

    expect(true)->toBeTrue();
});
