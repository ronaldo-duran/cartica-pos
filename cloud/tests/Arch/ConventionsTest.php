<?php

declare(strict_types=1);

/*
| `declare(strict_types=1)` en todo el codigo propio. Se lee el archivo en vez
| de usar el preset de Pest porque laravel/pint comparte el espacio de nombres
| App y el preset barreria sus clases.
*/

dataset('archivos propios', function (): array {
    $roots = ['app', 'config', 'database', 'routes', 'tests'];
    $files = [];

    foreach ($roots as $root) {
        $iterator = new RecursiveIteratorIterator(
            new RecursiveDirectoryIterator(base_path($root), FilesystemIterator::SKIP_DOTS),
        );

        foreach ($iterator as $file) {
            if ($file->getExtension() === 'php') {
                $files[] = str_replace(base_path().'/', '', $file->getPathname());
            }
        }
    }

    sort($files);

    return array_combine($files, array_map(fn (string $f): array => [$f], $files));
});

it('declara strict_types', function (string $file): void {
    expect(file_get_contents(base_path($file)))->toContain('declare(strict_types=1);');
})->with('archivos propios');

it('nunca abre la asignacion masiva con $guarded = []', function (string $file): void {
    expect(file_get_contents(base_path($file)))->not->toMatch('/\$guarded\s*=\s*\[\s*\]/');
})->with('archivos propios');
