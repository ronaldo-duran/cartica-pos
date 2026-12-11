<?php

declare(strict_types=1);

namespace App\Http\Controllers;

use App\Enums\RegisterPlatform;
use App\Models\AppRelease;
use Illuminate\Contracts\View\View;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Pagina publica de descarga de la app (RF-009-01, RF-009-07).
 */
final class DownloadController
{
    public function index(): View
    {
        $releases = [];
        foreach (RegisterPlatform::cases() as $platform) {
            $releases[$platform->value] = AppRelease::latestFor($platform);
        }

        return view('downloads.index', ['releases' => $releases]);
    }

    public function file(string $platform, string $version): StreamedResponse
    {
        $release = AppRelease::query()
            ->where('platform', $platform)
            ->where('version', $version)
            ->firstOrFail();

        abort_unless(Storage::disk('local')->exists($release->path), 404);

        return Storage::disk('local')->download($release->path, $release->file_name, [
            'Content-Type' => $release->platform === RegisterPlatform::Android
                ? 'application/vnd.android.package-archive'
                : 'application/vnd.microsoft.portable-executable',
            'X-Content-SHA256' => $release->sha256,
        ]);
    }
}
