<?php

declare(strict_types=1);

namespace App\Filament\Resources\Supplies;

use App\Enums\SupplyUnit;
use App\Filament\Resources\StockMovements\StockMovementResource;
use App\Filament\Resources\Supplies\Pages\ManageSupplies;
use App\Models\Supply;
use App\Models\User;
use App\Support\Inventory\Inventory;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\ActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\Filter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\Auth;
use UnitEnum;

/**
 * Insumos y existencias (RF-016-01, RF-016-04, RF-016-07).
 */
class SupplyResource extends Resource
{
    protected static ?string $model = Supply::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArchiveBox;

    protected static string|UnitEnum|null $navigationGroup = 'Inventario';

    protected static ?string $modelLabel = 'insumo';

    protected static ?string $pluralModelLabel = 'insumos';

    protected static ?string $recordTitleAttribute = 'name';

    protected static ?int $navigationSort = 40;

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')
                ->label('Nombre')
                ->helperText('Pan, carne molida, gaseosa 400 ml.')
                ->required()
                ->maxLength(80)
                ->unique(ignoreRecord: true),
            Select::make('unit')
                ->label('Unidad')
                ->options(SupplyUnit::options())
                ->required()
                ->native(false),
            TextInput::make('min_stock')
                ->label('Existencia minima')
                ->helperText('Por debajo de esto sale el aviso.')
                ->integer()
                ->minValue(0)
                ->maxValue(100_000_000)
                ->default(0)
                ->required(),
            Toggle::make('blocks_products')
                ->label('Agota sus productos al acabarse')
                ->default(true),
            Toggle::make('is_active')->label('Activo')->default(true),
        ])->columns(2);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->modifyQueryUsing(fn (Builder $query): Builder => $query->withSum('movements', 'quantity'))
            ->columns([
                TextColumn::make('name')->label('Insumo')->searchable()->sortable(),
                TextColumn::make('stock')
                    ->label('Existencia')
                    ->state(fn (Supply $record): string => $record->format($record->stock()))
                    ->badge()
                    ->color(fn (Supply $record): string => $record->isLow() ? 'danger' : 'success')
                    ->description(fn (Supply $record): ?string => $record->isLow() ? 'Bajo el minimo' : null),
                TextColumn::make('min_stock')
                    ->label('Minimo')
                    ->formatStateUsing(fn (Supply $record): string => $record->format($record->min_stock)),
                IconColumn::make('blocks_products')->label('Agota productos')->boolean(),
                IconColumn::make('is_active')->label('Activo')->boolean(),
            ])
            ->filters([
                Filter::make('low')
                    ->label('Bajo el minimo')
                    ->query(fn (Builder $query): Builder => $query->whereKey(self::lowIds())),
                TernaryFilter::make('is_active')->label('Activo'),
            ])
            ->defaultSort('name')
            ->recordActions([
                Action::make('purchase')
                    ->label('Entrada')
                    ->icon(Heroicon::OutlinedPlusCircle)
                    ->modalHeading(fn (Supply $record): string => 'Entrada de '.$record->name)
                    ->schema([
                        TextInput::make('quantity')->label('Cantidad')->integer()->minValue(1)->maxValue(100_000_000)->required(),
                        TextInput::make('supplier')->label('Proveedor')->maxLength(80),
                        TextInput::make('note')->label('Nota')->maxLength(160),
                    ])
                    ->action(function (Supply $record, array $data): void {
                        app(Inventory::class)->purchase(
                            $record,
                            self::int($data['quantity'] ?? 0),
                            self::user(),
                            self::text($data['supplier'] ?? null),
                            self::text($data['note'] ?? null),
                        );
                        Notification::make()->title('Entrada registrada.')->success()->send();
                    }),
                ActionGroup::make([
                    Action::make('waste')
                        ->label('Salida por merma')
                        ->icon(Heroicon::OutlinedMinusCircle)
                        ->modalHeading(fn (Supply $record): string => 'Merma de '.$record->name)
                        ->schema([
                            TextInput::make('quantity')->label('Cantidad')->integer()->minValue(1)->maxValue(100_000_000)->required(),
                            TextInput::make('reason')->label('Motivo')->helperText('Se daño, se vencio, se cayo.')->required()->maxLength(160),
                        ])
                        ->action(function (Supply $record, array $data): void {
                            app(Inventory::class)->waste(
                                $record,
                                self::int($data['quantity'] ?? 0),
                                self::user(),
                                self::text($data['reason'] ?? null) ?? '',
                            );
                            Notification::make()->title('Salida registrada.')->success()->send();
                        }),
                    Action::make('count')
                        ->label('Conteo fisico')
                        ->icon(Heroicon::OutlinedClipboardDocumentCheck)
                        ->modalHeading(fn (Supply $record): string => 'Conteo de '.$record->name)
                        ->modalDescription(fn (Supply $record): string => 'El sistema tiene '.$record->format($record->stock()).'. La diferencia queda como ajuste.')
                        ->schema([
                            TextInput::make('counted')->label('Lo que hay')->integer()->minValue(0)->maxValue(100_000_000)->required(),
                            TextInput::make('note')->label('Nota')->maxLength(160),
                        ])
                        ->action(function (Supply $record, array $data): void {
                            $movement = app(Inventory::class)->count(
                                $record,
                                self::int($data['counted'] ?? 0),
                                self::user(),
                                self::text($data['note'] ?? null),
                            );
                            Notification::make()
                                ->title('Conteo guardado. Ajuste: '.$record->format($movement->quantity).'.')
                                ->success()
                                ->send();
                        }),
                    Action::make('history')
                        ->label('Movimientos')
                        ->icon(Heroicon::OutlinedListBullet)
                        ->url(fn (Supply $record): string => StockMovementResource::getUrl('index', [
                            'filters' => ['supply_id' => ['value' => $record->id]],
                        ])),
                    EditAction::make(),
                    DeleteAction::make()
                        ->visible(fn (Supply $record): bool => ! $record->movements()->exists()),
                ]),
            ])
            ->emptyStateHeading('Todavia no hay insumos')
            ->emptyStateDescription('Crea los insumos y luego pon la receta en cada producto.');
    }

    /**
     * Cuantos insumos activos estan bajo el minimo.
     */
    public static function getNavigationBadge(): ?string
    {
        $low = count(self::lowIds());

        return $low > 0 ? (string) $low : null;
    }

    public static function getNavigationBadgeColor(): string
    {
        return 'danger';
    }

    public static function getNavigationBadgeTooltip(): string
    {
        return 'Insumos bajo el minimo';
    }

    /**
     * La comparacion con la suma se hace en PHP: sin SQL crudo.
     *
     * @return list<string>
     */
    public static function lowIds(): array
    {
        return array_values(Supply::query()
            ->where('is_active', true)
            ->withSum('movements', 'quantity')
            ->get()
            ->filter(fn (Supply $supply): bool => $supply->isLow())
            ->map(fn (Supply $supply): string => $supply->id)
            ->all());
    }

    public static function getPages(): array
    {
        return [
            'index' => ManageSupplies::route('/'),
        ];
    }

    private static function user(): User
    {
        $user = Auth::user();
        assert($user instanceof User);

        return $user;
    }

    private static function int(mixed $value): int
    {
        return is_numeric($value) ? (int) $value : 0;
    }

    private static function text(mixed $value): ?string
    {
        return is_string($value) && trim($value) !== '' ? $value : null;
    }
}
