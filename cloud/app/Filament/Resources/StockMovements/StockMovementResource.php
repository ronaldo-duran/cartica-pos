<?php

declare(strict_types=1);

namespace App\Filament\Resources\StockMovements;

use App\Enums\StockMovementKind;
use App\Filament\Resources\StockMovements\Pages\ListStockMovements;
use App\Models\StockMovement;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Forms\Components\DatePicker;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\Filter;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Carbon;
use UnitEnum;

/**
 * Historial de movimientos de inventario, solo lectura (RF-016-05,
 * RF-016-07).
 */
class StockMovementResource extends Resource
{
    protected static ?string $model = StockMovement::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArrowsRightLeft;

    protected static string|UnitEnum|null $navigationGroup = 'Inventario';

    protected static ?string $modelLabel = 'movimiento';

    protected static ?string $pluralModelLabel = 'movimientos';

    protected static ?int $navigationSort = 41;

    public static function table(Table $table): Table
    {
        $timezone = app(Tenant::class)->timezone();

        return $table
            ->modifyQueryUsing(fn (Builder $query): Builder => $query->with(['supply', 'order', 'user']))
            ->columns([
                TextColumn::make('occurred_at')
                    ->label('Fecha')
                    ->dateTime('d/m/Y H:i', $timezone)
                    ->sortable(),
                TextColumn::make('supply.name')->label('Insumo'),
                TextColumn::make('kind')
                    ->label('Tipo')
                    ->formatStateUsing(fn (StockMovementKind $state): string => $state->label())
                    ->badge(),
                TextColumn::make('quantity')
                    ->label('Cantidad')
                    ->formatStateUsing(fn (StockMovement $record): string => ($record->quantity > 0 ? '+' : '').$record->supply->format($record->quantity))
                    ->color(fn (StockMovement $record): string => $record->quantity < 0 ? 'danger' : 'success'),
                TextColumn::make('order.number')->label('Pedido')->placeholder('—'),
                TextColumn::make('supplier')->label('Proveedor')->placeholder('—'),
                TextColumn::make('note')->label('Nota o motivo')->placeholder('—')->wrap(),
                TextColumn::make('user.name')->label('Quien')->placeholder('Caja'),
            ])
            ->filters([
                SelectFilter::make('supply_id')->label('Insumo')->relationship('supply', 'name'),
                SelectFilter::make('kind')->label('Tipo')->options(StockMovementKind::options()),
                Filter::make('dates')
                    ->schema([
                        DatePicker::make('from')->label('Desde'),
                        DatePicker::make('until')->label('Hasta'),
                    ])
                    ->query(fn (Builder $query, array $data): Builder => self::between($query, $data, $timezone)),
            ])
            ->defaultSort('occurred_at', 'desc')
            ->emptyStateHeading('Todavia no hay movimientos');
    }

    /**
     * Fechas del dia del comercio, guardadas en UTC.
     *
     * @param  Builder<StockMovement>  $query
     * @param  array<array-key, mixed>  $data
     * @return Builder<StockMovement>
     */
    public static function between(Builder $query, array $data, string $timezone): Builder
    {
        $from = $data['from'] ?? null;
        $until = $data['until'] ?? null;

        if (is_string($from) && $from !== '') {
            $query->where('occurred_at', '>=', Carbon::parse($from, $timezone)->startOfDay()->utc());
        }

        if (is_string($until) && $until !== '') {
            $query->where('occurred_at', '<=', Carbon::parse($until, $timezone)->endOfDay()->utc());
        }

        return $query;
    }

    public static function canCreate(): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return [
            'index' => ListStockMovements::route('/'),
        ];
    }
}
