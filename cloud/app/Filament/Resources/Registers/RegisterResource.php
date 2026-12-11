<?php

declare(strict_types=1);

namespace App\Filament\Resources\Registers;

use App\Actions\Registers\GenerateLinkCode;
use App\Actions\Registers\RevokeRegister;
use App\Enums\RegisterStatus;
use App\Filament\Resources\Registers\Pages\CreateRegister;
use App\Filament\Resources\Registers\Pages\EditRegister;
use App\Filament\Resources\Registers\Pages\ListRegisters;
use App\Models\Register;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\EditAction;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Illuminate\Validation\Rules\Unique;

/**
 * Cajas del comercio (HU-001-04, HU-001-06).
 *
 * Desde aqui el dueno crea la caja, saca el codigo para vincularla y la
 * revoca si se pierde.
 */
class RegisterResource extends Resource
{
    protected static ?string $model = Register::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedComputerDesktop;

    protected static ?string $modelLabel = 'caja';

    protected static ?string $pluralModelLabel = 'cajas';

    protected static ?string $navigationLabel = 'Cajas';

    protected static ?string $recordTitleAttribute = 'name';

    protected static ?int $navigationSort = 3;

    /**
     * Cuantas cajas llevan mas de un dia sin sincronizar (RF-004-08).
     */
    public static function getNavigationBadge(): ?string
    {
        $count = Register::query()->stale()->count();

        return $count > 0 ? (string) $count : null;
    }

    public static function getNavigationBadgeColor(): string
    {
        return 'danger';
    }

    public static function getNavigationBadgeTooltip(): ?string
    {
        return 'Cajas que llevan mas de un dia sin sincronizar';
    }

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')
                ->label('Nombre')
                ->helperText('Como la reconoces: "Caja principal", "Barra".')
                ->required()
                ->maxLength(40),
            TextInput::make('prefix')
                ->label('Prefijo de pedidos')
                ->helperText('De 2 a 3 letras o numeros. Los pedidos de esta caja salen como C1-0042.')
                ->required()
                ->regex('/^[A-Za-z0-9]{2,3}$/')
                ->dehydrateStateUsing(fn (?string $state): string => strtoupper((string) $state))
                ->unique(
                    table: Register::class,
                    column: 'prefix',
                    ignoreRecord: true,
                    modifyRuleUsing: fn (Unique $rule): Unique => $rule->where('merchant_id', app(Tenant::class)->merchantId()),
                ),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('Nombre')->searchable()->sortable(),
                TextColumn::make('prefix')->label('Prefijo'),
                TextColumn::make('status')
                    ->label('Estado')
                    ->state(fn (Register $record): RegisterStatus => $record->status())
                    ->formatStateUsing(fn (RegisterStatus $state): string => $state->label())
                    ->color(fn (RegisterStatus $state): string => $state->color())
                    ->badge(),
                TextColumn::make('device_name')->label('Equipo')->placeholder('—'),
                TextColumn::make('last_seen_at')->label('Ultima conexion')->since()->placeholder('Nunca'),
                TextColumn::make('last_synced_at')
                    ->label('Ultima sincronizacion')
                    ->since()
                    ->placeholder('Nunca')
                    ->color(fn (Register $record): ?string => $record->isStale() ? 'danger' : null)
                    ->icon(fn (Register $record): ?Heroicon => $record->isStale() ? Heroicon::OutlinedExclamationTriangle : null)
                    ->tooltip(fn (Register $record): ?string => $record->isStale() ? 'Lleva mas de un dia sin sincronizar. Revisa que tenga internet.' : null),
            ])
            ->defaultSort('name')
            ->recordActions([
                self::linkCodeAction(),
                self::revokeAction(),
                EditAction::make(),
            ])
            ->emptyStateHeading('Todavia no hay cajas')
            ->emptyStateDescription('Crea una caja y vinculala con el codigo desde la app.');
    }

    public static function linkCodeAction(): Action
    {
        return Action::make('linkCode')
            ->label('Codigo de vinculacion')
            ->icon(Heroicon::OutlinedKey)
            ->requiresConfirmation()
            ->modalHeading('Generar codigo de vinculacion')
            ->modalDescription('El codigo sirve una sola vez y vence en 15 minutos. Si la caja ya estaba vinculada, el equipo actual deja de funcionar cuando se use el codigo nuevo.')
            ->action(function (Register $record): void {
                $code = app(GenerateLinkCode::class)->handle($record);

                Notification::make()
                    ->title('Codigo para '.$record->name.': '.$code)
                    ->body('Escribelo en la app de la caja. Vence en 15 minutos.')
                    ->success()
                    ->persistent()
                    ->send();
            });
    }

    public static function revokeAction(): Action
    {
        return Action::make('revoke')
            ->label('Revocar')
            ->icon(Heroicon::OutlinedNoSymbol)
            ->color('danger')
            ->requiresConfirmation()
            ->modalHeading('Revocar caja')
            ->modalDescription('La caja deja de sincronizar y avisa que debe vincularse otra vez. Lo que tenga pendiente no se borra.')
            ->visible(fn (Register $record): bool => $record->revoked_at === null && $record->linked_at !== null)
            ->action(function (Register $record): void {
                app(RevokeRegister::class)->handle($record);

                Notification::make()->title('Caja revocada')->success()->send();
            });
    }

    public static function getPages(): array
    {
        return [
            'index' => ListRegisters::route('/'),
            'create' => CreateRegister::route('/create'),
            'edit' => EditRegister::route('/{record}/edit'),
        ];
    }
}
