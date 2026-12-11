<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Models\AppRelease;
use App\Support\Tenancy\Tenant;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Rechaza versiones de la app que ya no hablan el esquema de eventos
 * (RF-004-09). Responde 426 `app_outdated`; la caja conserva lo pendiente y
 * pide actualizar (spec 009).
 */
final class EnsureSupportedApp
{
    public const string HEADER = 'X-App-Version';

    public function handle(Request $request, Closure $next): Response
    {
        $version = $request->header(self::HEADER);
        $minimum = AppRelease::minimumFor(app(Tenant::class)->register()?->platform);

        if (! is_string($version) || preg_match('/^\d+\.\d+\.\d+$/', $version) !== 1 || version_compare($version, $minimum, '<')) {
            return new JsonResponse(['error' => 'app_outdated', 'min_app_version' => $minimum], 426);
        }

        /** @var Response $response */
        $response = $next($request);

        return $response;
    }
}
