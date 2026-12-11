<?php

declare(strict_types=1);

namespace App\Filament\Resources\RegisterEvents\Pages;

use App\Filament\Resources\RegisterEvents\RegisterEventResource;
use Filament\Resources\Pages\ListRecords;

class ListRegisterEvents extends ListRecords
{
    protected static string $resource = RegisterEventResource::class;
}
