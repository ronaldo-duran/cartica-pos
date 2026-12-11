<?php

declare(strict_types=1);

use App\Providers\AppServiceProvider;
use App\Providers\Filament\OwnerPanelProvider;

return [
    AppServiceProvider::class,
    OwnerPanelProvider::class,
];
