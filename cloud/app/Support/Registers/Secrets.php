<?php

declare(strict_types=1);

namespace App\Support\Registers;

/**
 * Generacion y hash de los secretos de la caja (RF-001-08, RNF-001-04).
 *
 * - Token: `crt_` mas 40 caracteres aleatorios. El prefijo lo hace
 *   reconocible si aparece donde no debe (un log, un pegado).
 * - Codigo de vinculacion: 8 caracteres sin los que se confunden al
 *   dictarlos (0/O, 1/I/L).
 *
 * En la base solo queda el SHA-256 de cada uno. Basta un hash rapido porque
 * los dos tienen mucha entropia; el lento (bcrypt) es para PIN y contrasena.
 */
final class Secrets
{
    public const string TOKEN_PREFIX = 'crt_';

    public const string CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public const int CODE_LENGTH = 8;

    public static function newToken(): string
    {
        return self::TOKEN_PREFIX.self::random('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789', 40);
    }

    public static function newLinkCode(): string
    {
        return self::random(self::CODE_ALPHABET, self::CODE_LENGTH);
    }

    /**
     * El codigo se compara sin importar mayusculas, espacios ni guiones, que
     * es como la gente lo escribe al copiarlo.
     */
    public static function normalizeCode(string $code): string
    {
        return strtoupper((string) preg_replace('/[^A-Za-z0-9]/', '', $code));
    }

    public static function hash(string $secret): string
    {
        return hash('sha256', $secret);
    }

    private static function random(string $alphabet, int $length): string
    {
        $max = strlen($alphabet) - 1;
        $out = '';

        for ($i = 0; $i < $length; $i++) {
            $out .= $alphabet[random_int(0, $max)];
        }

        return $out;
    }
}
