<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Enums\RegisterPlatform;
use App\Models\AppRelease;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Storage;

/**
 * Publica una version de la app en la pagina de descarga (RF-009-01). Lo
 * corre Ronaldo en el servidor con el archivo ya firmado que dejo la
 * integracion continua.
 */
final class PublishRelease extends Command
{
    private const string SEMVER = '/^\d+\.\d+\.\d+$/';

    protected $signature = 'pos:release
        {platform : android o windows}
        {app_version : numero de version, por ejemplo 0.4.0}
        {file : ruta del APK o del instalador}
        {--min= : version minima compatible; por defecto, la minima de la ultima publicada}
        {--notes= : que cambia, en una linea}';

    protected $description = 'Publica una version de la app de caja para descargar y actualizar';

    public function handle(): int
    {
        $platform = RegisterPlatform::tryFrom($this->stringArgument('platform'));
        $version = $this->stringArgument('app_version');
        $file = $this->stringArgument('file');

        if ($platform === null) {
            $this->error('La plataforma debe ser android o windows.');

            return self::FAILURE;
        }

        $previous = AppRelease::latestFor($platform);
        $minimum = $this->option('min');
        $minimum = is_string($minimum) && $minimum !== '' ? $minimum : ($previous->min_version ?? config()->string('pos.min_app_version'));

        $problem = match (true) {
            preg_match(self::SEMVER, $version) !== 1 => 'La version debe tener la forma 1.2.3.',
            preg_match(self::SEMVER, $minimum) !== 1 => 'La version minima debe tener la forma 1.2.3.',
            version_compare($minimum, $version, '>') => 'La version minima no puede ser mayor que la publicada.',
            $previous !== null && version_compare($version, $previous->version, '<=') => 'Ya hay una version igual o mayor publicada ('.$previous->version.').',
            ! is_file($file) || ! is_readable($file) => 'No encuentro el archivo '.$file.'.',
            strtolower(pathinfo($file, PATHINFO_EXTENSION)) !== $platform->extension() => 'El archivo de '.$platform->label().' debe ser .'.$platform->extension().'.',
            default => null,
        };

        if ($problem !== null) {
            $this->error($problem);

            return self::FAILURE;
        }

        $name = sprintf('cartica-pos-%s.%s', $version, $platform->extension());
        $path = sprintf('releases/%s/%s', $platform->value, $name);
        $stream = fopen($file, 'rb');
        if ($stream === false || ! Storage::disk('local')->writeStream($path, $stream)) {
            $this->error('No pude guardar el archivo.');

            return self::FAILURE;
        }

        $notes = $this->option('notes');
        $release = AppRelease::query()->create([
            'platform' => $platform,
            'version' => $version,
            'min_version' => $minimum,
            'path' => $path,
            'file_name' => $name,
            'sha256' => (string) hash_file('sha256', $file),
            'size' => (int) filesize($file),
            'notes' => is_string($notes) && $notes !== '' ? mb_substr($notes, 0, 500) : null,
            'published_at' => now(),
        ]);

        $this->info(sprintf('Publicada %s %s (minima %s).', $platform->label(), $release->version, $release->min_version));
        $this->line('SHA-256: '.$release->sha256);

        return self::SUCCESS;
    }

    private function stringArgument(string $name): string
    {
        $value = $this->argument($name);

        return is_string($value) ? $value : '';
    }
}
