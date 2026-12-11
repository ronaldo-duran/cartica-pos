<?php

declare(strict_types=1);

namespace App\Providers;

use App\Support\Tenancy\Tenant;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Validation\Rules\Password;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Un comercio por peticion: se reinicia entre peticiones y trabajos.
        $this->app->scoped(Tenant::class);
    }

    public function boot(): void
    {
        $this->configurePasswords();
        $this->configureRateLimits();
    }

    /**
     * Minimo 8 caracteres y, en produccion, comprobada contra filtraciones
     * conocidas (RNF-001-03). En pruebas no se consulta el servicio externo.
     */
    private function configurePasswords(): void
    {
        Password::defaults(function (): Password {
            $rule = Password::min(8);

            return $this->app->isProduction() ? $rule->uncompromised() : $rule;
        });
    }

    /**
     * RNF-001-05. Los valores viven en config/security.php.
     */
    private function configureRateLimits(): void
    {
        RateLimiter::for('register-link', fn (Request $request): Limit => Limit::perMinute(
            config()->integer('security.rate_limits.register_link'),
        )->by('link|'.$request->ip()));

        RateLimiter::for('register-api', function (Request $request): Limit {
            $register = $this->app->make(Tenant::class)->register();

            return Limit::perMinute(config()->integer('security.rate_limits.register_api'))
                ->by('register|'.($register !== null ? $register->id : $request->ip()));
        });

        RateLimiter::for('downloads', fn (Request $request): Limit => Limit::perMinute(
            config()->integer('security.rate_limits.downloads'),
        )->by('downloads|'.$request->ip()));
    }
}
