<?php

declare(strict_types=1);

namespace App\Filament\Resources\RejectedEvents;

use App\Filament\Resources\RejectedEvents\Pages\ListRejectedEvents;
use App\Models\RejectedEvent;
use App\Support\Sync\EventLabels;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

/**
 * Eventos que la nube no acepto y quedaron en cuarentena en la caja
 * (CA-004-03). Solo lectura: se corrigen con una version nueva de la app.
 */
class RejectedEventResource extends Resource
{
    protected static ?string $model = RejectedEvent::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedExclamationCircle;

    protected static ?string $modelLabel = 'evento rechazado';

    protected static ?string $pluralModelLabel = 'eventos rechazados';

    protected static ?string $navigationLabel = 'Rechazados';

    protected static ?int $navigationSort = 5;

    public static function getNavigationBadge(): ?string
    {
        $count = RejectedEvent::query()->count();

        return $count > 0 ? (string) $count : null;
    }

    public static function getNavigationBadgeColor(): string
    {
        return 'danger';
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('created_at')
                    ->label('Recibido')
                    ->dateTime('d/m/Y H:i', app(Tenant::class)->timezone()),
                TextColumn::make('register.name')->label('Caja'),
                TextColumn::make('type')->label('Tipo')->formatStateUsing(fn (?string $state): string => EventLabels::for($state)),
                TextColumn::make('error')->label('Motivo')->wrap(),
                TextColumn::make('event_id')->label('Evento')->copyable()->toggleable(isToggledHiddenByDefault: true),
            ])
            ->defaultSort('created_at', 'desc')
            ->emptyStateHeading('Ningun evento rechazado');
    }

    public static function getPages(): array
    {
        return [
            'index' => ListRejectedEvents::route('/'),
        ];
    }
}
