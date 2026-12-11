<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Cabeceras de seguridad en todas las respuestas. La configuracion vive en
 * `config/security.php`.
 *
 * El panel usa la politica de contenido de Filament (necesita
 * `unsafe-inline` y `unsafe-eval` por Alpine, igual que en Cartica); la API
 * solo responde JSON y lleva la politica mas cerrada.
 */
final class SecurityHeaders
{
    public function handle(Request $request, Closure $next): Response
    {
        /** @var Response $response */
        $response = $next($request);

        $headers = $response->headers;

        $headers->set('X-Content-Type-Options', 'nosniff');
        $headers->set('X-Frame-Options', 'DENY');
        $headers->set('Referrer-Policy', 'strict-origin-when-cross-origin');
        $headers->set('Permissions-Policy', 'camera=(), microphone=(), geolocation=(), payment=()');
        $headers->set('Cross-Origin-Opener-Policy', 'same-origin');
        $headers->set('X-Permitted-Cross-Domain-Policies', 'none');
        $headers->set('Content-Security-Policy', $this->policy($request));

        if (config('security.hsts') === true && $request->isSecure()) {
            $headers->set('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
        }

        return $response;
    }

    private function policy(Request $request): string
    {
        /** @var array<string, string> $policies */
        $policies = config('security.csp');

        if ($request->is('api/*')) {
            return $policies['api'];
        }

        return $policies['panel'];
    }
}
