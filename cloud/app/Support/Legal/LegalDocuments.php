<?php

declare(strict_types=1);

namespace App\Support\Legal;

/**
 * Los documentos que el dueno acepta al crear la cuenta.
 *
 * El texto vive en `resources/views/legal/<documento>.blade.php` y la version
 * en `config/legal.php`. Cambiar el texto obliga a subir la version: el hash
 * guardado prueba que texto exacto se acepto.
 */
final class LegalDocuments
{
    public const string TERMS = 'terms';

    public const string PRIVACY = 'privacy';

    /**
     * @return list<string>
     */
    public static function all(): array
    {
        return [self::TERMS, self::PRIVACY];
    }

    public static function version(): string
    {
        return config()->string('legal.version');
    }

    public static function title(string $document): string
    {
        return match ($document) {
            self::TERMS => 'Terminos y condiciones',
            self::PRIVACY => 'Politica de tratamiento de datos',
            default => abort(404),
        };
    }

    public static function render(string $document): string
    {
        return match ($document) {
            self::TERMS => view('legal.terms')->render(),
            self::PRIVACY => view('legal.privacy')->render(),
            default => abort(404),
        };
    }

    public static function textHash(string $document): string
    {
        return hash('sha256', self::render($document));
    }
}
