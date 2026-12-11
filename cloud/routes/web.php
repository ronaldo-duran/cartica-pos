<?php

declare(strict_types=1);

use App\Http\Controllers\DownloadController;
use App\Support\Legal\LegalDocuments;
use Illuminate\Support\Facades\Route;

Route::redirect('/', '/panel');

// Documentos legales publicos que el dueno acepta al registrarse (RF-001-01).
Route::get('legal/{document}', fn (string $document) => view('legal.page', [
    'title' => LegalDocuments::title($document),
    'body' => LegalDocuments::render($document),
]))->whereIn('document', LegalDocuments::all())->name('legal.show');

// Descarga de la app sin tienda (spec 009).
Route::get('descargar', [DownloadController::class, 'index'])->name('downloads.index');
Route::get('descargar/{platform}/{version}', [DownloadController::class, 'file'])
    ->whereIn('platform', ['android', 'windows'])
    ->where('version', '\d+\.\d+\.\d+')
    ->middleware('throttle:downloads')
    ->name('downloads.file');

// Guia de arranque para el comercio (spec 010, RF-010-07).
Route::view('guia', 'guide.index')->name('guide');
