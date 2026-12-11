<?php

declare(strict_types=1);

/*
| `declare(strict_types=1)` en todo el codigo propio y nada de `$guarded = []`
| en el codigo de la aplicacion. Se leen los archivos en vez de usar el preset
| de Pest porque laravel/pint comparte el espacio de nombres App y el preset
| barreria sus clases.
*/

const CLOUD_ROOT = __DIR__.'/../..';

/**
 * @param  list<string>  $roots
 * @return array<string, array{0: string}>
 */
function php_files_in(array $roots): array
{
    $files = [];

    foreach ($roots as $root) {
        $iterator = new RecursiveIteratorIterator(
            new RecursiveDirectoryIterator(CLOUD_ROOT.'/'.$root, FilesystemIterator::SKIP_DOTS),
        );

        foreach ($iterator as $file) {
            if ($file->getExtension() === 'php') {
                $files[] = str_replace(CLOUD_ROOT.'/', '', $file->getPathname());
            }
        }
    }

    sort($files);

    return array_combine($files, array_map(fn (string $f): array => [$f], $files));
}

dataset('archivos propios', fn (): array => php_files_in(['app', 'config', 'database', 'routes', 'tests']));

dataset('codigo de la aplicacion', fn (): array => php_files_in(['app', 'config', 'database', 'routes']));

it('declara strict_types', function (string $file): void {
    expect(file_get_contents(CLOUD_ROOT.'/'.$file))->toContain('declare(strict_types=1);');
})->with('archivos propios');

it('nunca abre la asignacion masiva con $guarded = []', function (string $file): void {
    expect(file_get_contents(CLOUD_ROOT.'/'.$file))->not->toMatch('/\$guarded\s*=\s*\[\s*\]/');
})->with('codigo de la aplicacion');

it('no usa SQL crudo fuera de app/Support/Database', function (string $file): void {
    if (str_starts_with($file, 'app/Support/Database/')) {
        expect(true)->toBeTrue();

        return;
    }

    expect(file_get_contents(CLOUD_ROOT.'/'.$file))
        ->not->toMatch('/DB::(raw|statement|select|unprepared)\(|->(whereRaw|selectRaw|orderByRaw|havingRaw)\(/');
})->with('codigo de la aplicacion');

// Se lee el archivo: laravel/pint tambien declara App\Actions y el preset
// de Pest se confunde con sus clases.
it('declara finales las acciones', function (string $file): void {
    expect(file_get_contents(CLOUD_ROOT.'/'.$file))->toMatch('/^final (readonly )?class /m');
})->with(fn (): array => php_files_in(['app/Actions']));

it('no guarda dinero con decimales en la base (RNF-002-02)', function (string $file): void {
    expect(file_get_contents(CLOUD_ROOT.'/'.$file))->not->toMatch('/->(float|double|decimal|unsignedDecimal)\(/');
})->with(fn (): array => php_files_in(['database/migrations']));
