<?php

declare(strict_types=1);

namespace App\Filament\Resources\Orders;

use App\Enums\OrderStatus;
use App\Filament\Resources\Orders\Pages\ListOrders;
use App\Filament\Resources\Orders\Pages\ViewOrder;
use App\Filament\Resources\Shifts\ShiftResource;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Payment;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Actions\ViewAction;
use Filament\Infolists\Components\RepeatableEntry;
use Filament\Infolists\Components\TextEntry;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Grid;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

/**
 * Pedidos de las cajas (spec 003). Solo lectura: se venden en la caja.
 */
class OrderResource extends Resource
{
    protected static ?string $model = Order::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedReceiptPercent;

    protected static ?string $modelLabel = 'pedido';

    protected static ?string $pluralModelLabel = 'pedidos';

    protected static ?string $navigationLabel = 'Pedidos';

    protected static ?int $navigationSort = 0;

    protected static ?string $recordTitleAttribute = 'number';

    public static function table(Table $table): Table
    {
        $zone = app(Tenant::class)->timezone();

        return $table
            ->columns([
                TextColumn::make('number')->label('Numero')->searchable(),
                TextColumn::make('created_at')->label('Hora')->dateTime('d/m/Y H:i', $zone)->sortable(),
                TextColumn::make('title')->label('Pedido')->state(fn (Order $record): string => $record->title()),
                TextColumn::make('register.name')->label('Caja'),
                TextColumn::make('status')
                    ->label('Estado')
                    ->badge()
                    ->formatStateUsing(fn (OrderStatus $state): string => $state->label())
                    ->color(fn (OrderStatus $state): string => $state->color()),
                TextColumn::make('total')->label('Total')->formatStateUsing(fn (?int $state): string => ShiftResource::money($state))->placeholder('—'),
            ])
            ->defaultSort('created_at', 'desc')
            ->filters([
                SelectFilter::make('status')->label('Estado')->options([
                    OrderStatus::Open->value => OrderStatus::Open->label(),
                    OrderStatus::Paid->value => OrderStatus::Paid->label(),
                    OrderStatus::Voided->value => OrderStatus::Voided->label(),
                ]),
                SelectFilter::make('register_id')->label('Caja')->relationship('register', 'name'),
            ])
            ->recordActions([ViewAction::make()])
            ->emptyStateHeading('Todavia no hay pedidos')
            ->emptyStateDescription('Los pedidos se toman en la caja y llegan solos.');
    }

    public static function infolist(Schema $schema): Schema
    {
        $zone = app(Tenant::class)->timezone();

        return $schema->components([
            Grid::make(4)->columnSpanFull()->schema([
                TextEntry::make('title')->label('Pedido')->state(fn (Order $record): string => $record->title()),
                TextEntry::make('status')->label('Estado')->badge()
                    ->formatStateUsing(fn (OrderStatus $state): string => $state->label())
                    ->color(fn (OrderStatus $state): string => $state->color()),
                TextEntry::make('creator.name')->label('Tomo el pedido')->placeholder('—'),
                TextEntry::make('created_at')->label('Hora')->dateTime('d/m/Y H:i', $zone),
                TextEntry::make('customer_phone')->label('Telefono')->visible(fn (Order $record): bool => $record->customer_phone !== null),
                TextEntry::make('customer_address')->label('Direccion')->visible(fn (Order $record): bool => $record->customer_address !== null),
                TextEntry::make('delivery_fee')->label('Domicilio')->formatStateUsing(fn (int $state): string => ShiftResource::money($state))->visible(fn (Order $record): bool => $record->delivery_fee > 0),
                TextEntry::make('discount')->label('Descuento')->formatStateUsing(fn (int $state): string => ShiftResource::money(-$state))->visible(fn (Order $record): bool => $record->discount > 0),
                TextEntry::make('discount_reason')->label('Motivo del descuento')->visible(fn (Order $record): bool => $record->discount_reason !== null),
                TextEntry::make('total')->label('Total')->formatStateUsing(fn (?int $state): string => ShiftResource::money($state))->placeholder('Sin cobrar'),
                TextEntry::make('void_reason')->label('Motivo de la anulacion')->visible(fn (Order $record): bool => $record->void_reason !== null),
            ]),
            RepeatableEntry::make('items')
                ->label('Items')
                ->columns(4)
                ->columnSpanFull()
                ->schema([
                    TextEntry::make('name')->label('Producto')
                        ->formatStateUsing(fn (OrderItem $record): string => $record->quantity.' x '.$record->name),
                    TextEntry::make('modifiers')->label('Adicionales y nota')
                        ->state(fn (OrderItem $record): string => implode(' · ', array_filter([
                            ...array_column($record->modifiers, 'name'),
                            $record->note,
                        ])) ?: '—'),
                    TextEntry::make('line_total')->label('Valor')->formatStateUsing(fn (int $state): string => ShiftResource::money($state)),
                    TextEntry::make('removed_reason')->label('Anulado')
                        ->state(fn (OrderItem $record): string => $record->removed_at === null ? '—' : ($record->removed_reason ?? 'Quitado antes de enviar')),
                ]),
            RepeatableEntry::make('payments')
                ->label('Pagos')
                ->columns(2)
                ->columnSpanFull()
                ->placeholder('Sin pagos')
                ->schema([
                    TextEntry::make('method')->label('Medio')->formatStateUsing(fn (Payment $record): string => $record->method->label()),
                    TextEntry::make('amount')->label('Valor')->formatStateUsing(fn (int $state): string => ShiftResource::money($state)),
                ]),
        ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListOrders::route('/'),
            'view' => ViewOrder::route('/{record}'),
        ];
    }
}
