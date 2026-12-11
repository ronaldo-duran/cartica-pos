<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\RegisterPlatform;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;

/**
 * Version publicada de la app para una plataforma (RF-009-01, RF-009-03).
 *
 * @property string $id
 * @property RegisterPlatform $platform
 * @property string $version
 * @property string $min_version
 * @property string $path
 * @property string $file_name
 * @property string $sha256
 * @property int $size
 * @property string|null $notes
 * @property Carbon $published_at
 */
class AppRelease extends Model
{
    use HasUlids;

    public $timestamps = false;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'platform',
        'version',
        'min_version',
        'path',
        'file_name',
        'sha256',
        'size',
        'notes',
        'published_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'platform' => RegisterPlatform::class,
            'size' => 'integer',
            'published_at' => 'datetime',
        ];
    }

    /**
     * La ultima por numero de version, no por fecha: una correccion de una
     * version vieja no la reemplaza.
     */
    public static function latestFor(RegisterPlatform $platform): ?self
    {
        return self::query()
            ->where('platform', $platform->value)
            ->get()
            ->sort(fn (self $a, self $b): int => version_compare($b->version, $a->version))
            ->first();
    }

    /**
     * Version minima que la nube acepta de esa plataforma: la mayor entre la
     * configurada y la que pide la ultima version publicada.
     */
    public static function minimumFor(?RegisterPlatform $platform): string
    {
        $configured = config()->string('pos.min_app_version');
        $latest = $platform === null ? null : self::latestFor($platform);

        return $latest !== null && version_compare($latest->min_version, $configured, '>') ? $latest->min_version : $configured;
    }

    /**
     * @return array{version: string, min_version: string, url: string, sha256: string, size: int, notes: string|null, published_at: string}
     */
    public function toApi(): array
    {
        return [
            'version' => $this->version,
            'min_version' => $this->min_version,
            'url' => route('downloads.file', ['platform' => $this->platform->value, 'version' => $this->version]),
            'sha256' => $this->sha256,
            'size' => $this->size,
            'notes' => $this->notes,
            'published_at' => $this->published_at->toIso8601ZuluString(),
        ];
    }
}
