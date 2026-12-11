<?php

declare(strict_types=1);

namespace App\Filament\Resources\RegisterEvents;

use App\Filament\Resources\RegisterEvents\Pages\ListRegisterEvents;
use App\Models\RegisterEvent;
use App\Support\Sync\EventLabels;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\Filter;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;

/**
 * Lo que subieron las cajas, en orden (HU-004-01). Solo lectura.
 */
class RegisterEventResource extends Resource
{
    protected static ?string $model = RegisterEvent::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArrowsUpDown;

    protected static ?string $modelLabel = 'evento';

    protected static ?string $pluralModelLabel = 'actividad de las cajas';

    protected static ?string $navigationLabel = 'Actividad';

    protected static ?int $navigationSort = 4;

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('occurred_at')
                    ->label('Hora en la caja')
                    ->dateTime('d/m/Y H:i:s', app(Tenant::class)->timezone()),
                TextColumn::make('register.name')->label('Caja'),
                TextColumn::make('staffMember.name')->label('Persona')->placeholder('—'),
                TextColumn::make('type')
                    ->label('Que paso')
                    ->formatStateUsing(fn (string $state): string => EventLabels::for($state)),
                IconColumn::make('needs_review')
                    ->label('Reloj desfasado')
                    ->boolean()
                    ->trueIcon(Heroicon::OutlinedExclamationTriangle)
                    ->trueColor('warning')
                    ->falseIcon(Heroicon::OutlinedCheck)
                    ->falseColor('gray'),
            ])
            ->defaultSort('id', 'desc')
            ->filters([
                SelectFilter::make('register_id')->label('Caja')->relationship('register', 'name'),
                Filter::make('needs_review')
                    ->label('Solo para revisar')
                    ->query(fn (Builder $query): Builder => $query->where('needs_review', true)),
            ])
            ->emptyStateHeading('Las cajas aun no han subido nada');
    }

    public static function getPages(): array
    {
        return [
            'index' => ListRegisterEvents::route('/'),
        ];
    }
}
