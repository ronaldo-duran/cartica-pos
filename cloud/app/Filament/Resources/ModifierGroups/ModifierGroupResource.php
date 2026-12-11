<?php

declare(strict_types=1);

namespace App\Filament\Resources\ModifierGroups;

use App\Filament\Resources\ModifierGroups\Pages\CreateModifierGroup;
use App\Filament\Resources\ModifierGroups\Pages\EditModifierGroup;
use App\Filament\Resources\ModifierGroups\Pages\ListModifierGroups;
use App\Filament\Resources\Products\ProductResource;
use App\Models\ModifierGroup;
use BackedEnum;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use UnitEnum;

/**
 * Grupos de adicionales con sus opciones (RF-002-03). Un grupo se comparte
 * entre productos.
 */
class ModifierGroupResource extends Resource
{
    protected static ?string $model = ModifierGroup::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedAdjustmentsHorizontal;

    protected static string|UnitEnum|null $navigationGroup = 'Carta';

    protected static ?string $modelLabel = 'grupo de adicionales';

    protected static ?string $pluralModelLabel = 'adicionales';

    protected static ?int $navigationSort = 12;

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')
                ->label('Nombre')
                ->helperText('Lo que ve el cajero: "Salsas", "Termino de la carne".')
                ->required()
                ->maxLength(80)
                ->columnSpanFull(),
            TextInput::make('min_choices')
                ->label('Minimo a elegir')
                ->helperText('0 si es opcional.')
                ->integer()
                ->minValue(0)
                ->maxValue(20)
                ->default(0)
                ->required(),
            TextInput::make('max_choices')
                ->label('Maximo a elegir')
                ->integer()
                ->minValue(1)
                ->maxValue(20)
                ->default(1)
                ->gte('min_choices')
                ->required(),
            Repeater::make('options')
                ->label('Opciones')
                ->relationship()
                ->orderColumn('position')
                ->schema([
                    TextInput::make('name')->label('Opcion')->required()->maxLength(80),
                    TextInput::make('price')
                        ->label('Precio adicional')
                        ->prefix('$')
                        ->integer()
                        ->minValue(0)
                        ->maxValue(10_000_000)
                        ->default(0)
                        ->required(),
                    Toggle::make('is_active')->label('Activa')->default(true),
                    ProductResource::recipe()
                        ->label('Receta de la opcion')
                        ->helperText('Por ejemplo, "queso extra" gasta 30 g de queso.'),
                ])
                ->columns(3)
                ->minItems(1)
                ->defaultItems(1)
                ->addActionLabel('Agregar opcion')
                ->columnSpanFull(),
        ])->columns(2);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('Nombre')->searchable(),
                TextColumn::make('options_count')->label('Opciones')->counts('options'),
                TextColumn::make('products_count')->label('Productos')->counts('products'),
            ])
            ->defaultSort('name')
            ->recordActions([EditAction::make(), DeleteAction::make()]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListModifierGroups::route('/'),
            'create' => CreateModifierGroup::route('/create'),
            'edit' => EditModifierGroup::route('/{record}/edit'),
        ];
    }
}
