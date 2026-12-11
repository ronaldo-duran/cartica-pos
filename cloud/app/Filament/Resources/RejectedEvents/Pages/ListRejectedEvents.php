<?php

declare(strict_types=1);

namespace App\Filament\Resources\RejectedEvents\Pages;

use App\Filament\Resources\RejectedEvents\RejectedEventResource;
use Filament\Resources\Pages\ListRecords;

class ListRejectedEvents extends ListRecords
{
    protected static string $resource = RejectedEventResource::class;
}
