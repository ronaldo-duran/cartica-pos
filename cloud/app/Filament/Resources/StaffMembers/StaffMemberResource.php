<?php

declare(strict_types=1);

namespace App\Filament\Resources\StaffMembers;

use App\Enums\StaffRole;
use App\Filament\Resources\StaffMembers\Pages\CreateStaffMember;
use App\Filament\Resources\StaffMembers\Pages\EditStaffMember;
use App\Filament\Resources\StaffMembers\Pages\ListStaffMembers;
use App\Models\StaffMember;
use BackedEnum;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

/**
 * Personas de la caja (HU-001-03, RF-001-05, RF-001-06).
 *
 * El PIN se escribe dos veces, nunca se muestra y no se guarda por el
 * formulario: lo cifra la accion. Al editar es opcional (solo si se cambia).
 * No se borra a nadie: se desactiva, porque sus ventas siguen siendo suyas.
 */
class StaffMemberResource extends Resource
{
    protected static ?string $model = StaffMember::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedUsers;

    protected static ?string $modelLabel = 'persona de caja';

    protected static ?string $pluralModelLabel = 'personas de caja';

    protected static ?string $navigationLabel = 'Personas';

    protected static ?string $recordTitleAttribute = 'name';

    protected static ?int $navigationSort = 2;

    public static function form(Schema $schema): Schema
    {
        $creating = static fn (string $operation): bool => $operation === 'create';

        return $schema->components([
            TextInput::make('name')
                ->label('Nombre')
                ->required()
                ->maxLength(80),
            Select::make('role')
                ->label('Rol')
                ->options(StaffRole::options())
                ->required()
                ->native(false),
            TextInput::make('pin')
                ->label(fn (string $operation): string => $creating($operation) ? 'PIN' : 'PIN nuevo (opcional)')
                ->helperText('De 4 a 6 digitos. No se vuelve a mostrar.')
                ->password()
                ->revealable(false)
                ->required($creating)
                ->regex('/^\d{4,6}$/')
                ->same('pin_confirmation')
                ->dehydrated(false),
            TextInput::make('pin_confirmation')
                ->label('Repite el PIN')
                ->password()
                ->revealable(false)
                ->required(fn (callable $get): bool => filled($get('pin')))
                ->dehydrated(false),
            Toggle::make('is_active')
                ->label('Activa')
                ->helperText('Una persona inactiva no puede entrar a ninguna caja.')
                ->default(true)
                ->hiddenOn('create'),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('Nombre')->searchable()->sortable(),
                TextColumn::make('role')
                    ->label('Rol')
                    ->formatStateUsing(fn (StaffRole $state): string => $state->label())
                    ->badge(),
                IconColumn::make('is_active')->label('Activa')->boolean(),
            ])
            ->defaultSort('name')
            ->recordActions([
                EditAction::make(),
            ])
            ->emptyStateHeading('Todavia no hay personas')
            ->emptyStateDescription('Crea a cada persona que usa la caja con su PIN y su rol.');
    }

    public static function getPages(): array
    {
        return [
            'index' => ListStaffMembers::route('/'),
            'create' => CreateStaffMember::route('/create'),
            'edit' => EditStaffMember::route('/{record}/edit'),
        ];
    }
}
