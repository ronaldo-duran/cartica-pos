<?php

declare(strict_types=1);

namespace App\Filament\Resources\Stations\Pages;

use App\Filament\Concerns\BumpsMenuOnReorder;
use App\Filament\Resources\Stations\StationResource;
use Filament\Actions\CreateAction;
use Filament\Resources\Pages\ManageRecords;

class ManageStations extends ManageRecords
{
    use BumpsMenuOnReorder;

    protected static string $resource = StationResource::class;

    protected function getHeaderActions(): array
    {
        return [CreateAction::make()->label('Nueva estacion')];
    }
}
