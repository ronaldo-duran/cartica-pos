<?php

declare(strict_types=1);

use App\Http\Api\V1\Controllers\AppVersionController;
use App\Http\Api\V1\Controllers\BootstrapController;
use App\Http\Api\V1\Controllers\EventsController;
use App\Http\Api\V1\Controllers\LinkRegisterController;
use App\Http\Api\V1\Controllers\MenuController;
use App\Http\Api\V1\Controllers\PingController;
use App\Http\Middleware\AuthenticateRegister;
use App\Http\Middleware\EnsureSupportedApp;
use Illuminate\Support\Facades\Route;

/*
 * API de la caja, version 1. Contrato en docs/contracts/api-v1.md.
 */
Route::prefix('v1')->name('api.v1.')->group(function (): void {
    Route::post('registers/link', LinkRegisterController::class)
        ->middleware('throttle:register-link')
        ->name('registers.link');

    Route::middleware([AuthenticateRegister::class, 'throttle:register-api'])->group(function (): void {
        Route::get('bootstrap', BootstrapController::class)->name('bootstrap');
        Route::get('ping', PingController::class)->name('ping');
        Route::get('app-version', AppVersionController::class)->name('app-version');
        Route::get('menu', MenuController::class)->name('menu');
        Route::post('events', EventsController::class)
            ->middleware(EnsureSupportedApp::class)
            ->name('events');
    });
});
