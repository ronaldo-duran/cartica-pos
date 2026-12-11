<?php

declare(strict_types=1);

namespace App\Support\Photos;

use GdImage;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Guarda una foto subida en el panel (spec 008, PA-002-01). Se valida por
 * contenido, no por extension, y se recodifica siempre a WebP con nombre
 * aleatorio: lo que queda en el disco nunca es el archivo que subieron.
 */
final class PhotoStore
{
    public const string DISK = 'public';

    public const int MAX_BYTES = 5 * 1024 * 1024;

    public const int MAX_SIDE = 1200;

    public const int MAX_SOURCE_PIXELS = 40_000_000;

    public static function store(UploadedFile $file, string $directory, string $field = 'photo'): string
    {
        $bytes = $file->getSize() > 0 && $file->getSize() <= self::MAX_BYTES ? (string) file_get_contents($file->getRealPath()) : '';

        return self::storeBytes($bytes, $directory, $field);
    }

    public static function storeBytes(string $bytes, string $directory, string $field = 'photo'): string
    {
        if (strlen($bytes) > self::MAX_BYTES) {
            $bytes = '';
        }
        $size = $bytes === '' ? false : @getimagesizefromstring($bytes);

        if ($size === false
            || ! in_array($size[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP], true)
            || $size[0] * $size[1] > self::MAX_SOURCE_PIXELS) {
            throw ValidationException::withMessages([$field => 'Sube una foto JPG, PNG o WebP de hasta 5 MB.']);
        }

        $source = @imagecreatefromstring($bytes);
        if (! $source instanceof GdImage) {
            throw ValidationException::withMessages([$field => 'No se pudo leer la foto.']);
        }

        $image = self::fit($source);
        ob_start();
        imagewebp($image, null, 80);
        $webp = (string) ob_get_clean();

        $path = trim($directory, '/').'/'.Str::lower((string) Str::ulid()).'.webp';
        Storage::disk(self::DISK)->put($path, $webp);

        return $path;
    }

    /**
     * QR del comercio (RF-014-01): se recodifica a PNG sin perdida para que
     * siga leyendose, de maximo 600 px.
     */
    public static function storeQr(UploadedFile $file, string $field = 'breb_qr_path'): string
    {
        $bytes = $file->getSize() > 0 && $file->getSize() <= 2 * 1024 * 1024 ? (string) file_get_contents($file->getRealPath()) : '';
        $size = $bytes === '' ? false : @getimagesizefromstring($bytes);

        if ($size === false || ! in_array($size[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP], true) || $size[0] * $size[1] > self::MAX_SOURCE_PIXELS) {
            throw ValidationException::withMessages([$field => 'Sube la imagen del QR en PNG, JPG o WebP de hasta 2 MB.']);
        }

        $source = @imagecreatefromstring($bytes);
        if (! $source instanceof GdImage) {
            throw ValidationException::withMessages([$field => 'No se pudo leer la imagen del QR.']);
        }

        $side = max(imagesx($source), imagesy($source));
        if ($side > 600) {
            $scaled = imagescale($source, (int) round(imagesx($source) * 600 / $side), -1, IMG_NEAREST_NEIGHBOUR);
            $source = $scaled instanceof GdImage ? $scaled : $source;
        }

        ob_start();
        imagepng($source, null, 9);
        $png = (string) ob_get_clean();

        $path = 'breb/'.Str::lower((string) Str::ulid()).'.png';
        Storage::disk(self::DISK)->put($path, $png);

        return $path;
    }

    /**
     * El QR como data URI para que la caja lo muestre sin internet.
     */
    public static function dataUri(?string $path): ?string
    {
        if ($path === null || ! Storage::disk(self::DISK)->exists($path)) {
            return null;
        }

        return 'data:image/png;base64,'.base64_encode((string) Storage::disk(self::DISK)->get($path));
    }

    public static function url(?string $path): ?string
    {
        return $path === null ? null : Storage::disk(self::DISK)->url($path);
    }

    public static function delete(?string $path): void
    {
        if ($path !== null) {
            Storage::disk(self::DISK)->delete($path);
        }
    }

    private static function fit(GdImage $source): GdImage
    {
        $width = imagesx($source);
        $height = imagesy($source);
        $scale = min(1, self::MAX_SIDE / max($width, $height));
        $w = max(1, (int) round($width * $scale));
        $h = max(1, (int) round($height * $scale));

        $image = imagecreatetruecolor($w, $h);
        imagealphablending($image, false);
        imagesavealpha($image, true);
        imagecopyresampled($image, $source, 0, 0, 0, 0, $w, $h, $width, $height);

        return $image;
    }
}
