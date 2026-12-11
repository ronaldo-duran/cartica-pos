<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Models\Register;
use App\Models\Scopes\MerchantScope;
use App\Support\Registers\Secrets;
use App\Support\Tenancy\Tenant;
use Closure;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Autentica la caja por su token (RF-001-09, RNF-001-04) y fija el comercio
 * de la peticion (RNF-001-01).
 *
 * - Sin token o con uno desconocido: 401 `unauthenticated`.
 * - Con el token de una caja revocada: 401 `register_revoked`, para que la
 *   app avise y conserve lo pendiente (CA-001-04).
 */
final readonly class AuthenticateRegister
{
    public function __construct(private Tenant $tenant) {}

    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->bearerToken();

        if ($token === null || ! str_starts_with($token, Secrets::TOKEN_PREFIX)) {
            return $this->reject('unauthenticated');
        }

        $register = Register::query()
            ->withoutGlobalScope(MerchantScope::class)
            ->where('token_hash', Secrets::hash($token))
            ->first();

        if ($register === null) {
            return $this->reject('unauthenticated');
        }

        if ($register->revoked_at !== null) {
            return $this->reject('register_revoked');
        }

        $this->tenant->actAsRegister($register);
        $this->touch($register);

        /** @var Response $response */
        $response = $next($request);

        return $response;
    }

    private function touch(Register $register): void
    {
        $every = config()->integer('pos.last_seen_every_seconds');

        if ($register->last_seen_at === null || $register->last_seen_at->lt(now()->subSeconds($every))) {
            $register->last_seen_at = now();
            $register->saveQuietly();
        }
    }

    private function reject(string $error): JsonResponse
    {
        return new JsonResponse(['error' => $error], 401);
    }
}
