<?php

declare(strict_types=1);

namespace App\Filament\Resources\Stations;

use App\Filament\Resources\Stations\Pages\ManageStations;
use App\Models\Station;
use BackedEnum;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\TextInput;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use UnitEnum;

/**
 * Estaciones de destino de la comanda (RF-002-02, PA-002-02).
 */
class StationResource extends Resource
{
    protected static ?string $model = Station::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedFire;

    protected static string|UnitEnum|null $navigationGroup = 'Carta';

    protected static ?string $modelLabel = 'estacion';

    protected static ?string $pluralModelLabel = 'estaciones';

    protected static ?int $navigationSort = 14;

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')
                ->label('Nombre')
                ->helperText('A donde va la comanda: Cocina, Bar, Parrilla.')
                ->required()
                ->maxLength(40),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('Nombre'),
            ])
            ->reorderable('position')
            ->defaultSort('position')
            ->recordActions([EditAction::make(), DeleteAction::make()]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ManageStations::route('/'),
        ];
    }
}
