<?php

declare(strict_types=1);

namespace App\Filament\Resources\Shifts;

use App\Enums\PaymentMethod;
use App\Filament\Resources\Shifts\Pages\ListShifts;
use App\Filament\Resources\Shifts\Pages\ViewShift;
use App\Models\CashMovement;
use App\Models\Shift;
use App\Support\Shifts\ShiftLedger;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Actions\ViewAction;
use Filament\Infolists\Components\RepeatableEntry;
use Filament\Infolists\Components\TextEntry;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Grid;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Support\Number;

/**
 * Turnos de las cajas con su cuadre (spec 006). Solo lectura: los turnos se
 * abren y cierran en la caja.
 */
class ShiftResource extends Resource
{
    protected static ?string $model = Shift::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedBanknotes;

    protected static ?string $modelLabel = 'turno';

    protected static ?string $pluralModelLabel = 'turnos';

    protected static ?string $navigationLabel = 'Turnos';

    protected static ?int $navigationSort = 1;

    public static function money(?int $pesos): string
    {
        if ($pesos === null) {
            return '—';
        }

        return ($pesos < 0 ? '-' : '').'$ '.Number::format(abs($pesos), locale: 'es_CO');
    }

    public static function table(Table $table): Table
    {
        $zone = app(Tenant::class)->timezone();

        return $table
            ->columns([
                TextColumn::make('opened_at')->label('Abierto')->dateTime('d/m/Y H:i', $zone)->sortable(),
                TextColumn::make('register.name')->label('Caja'),
                TextColumn::make('opener.name')->label('Abrio')->placeholder('—'),
                TextColumn::make('closed_at')->label('Cerrado')->dateTime('d/m/Y H:i', $zone)->placeholder('Abierto'),
                TextColumn::make('cash_difference')
                    ->label('Diferencia en efectivo')
                    ->state(fn (Shift $record): ?int => ShiftLedger::for($record)->difference($record, PaymentMethod::Cash))
                    ->formatStateUsing(fn (?int $state): string => self::money($state))
                    ->placeholder('—')
                    ->color(fn (?int $state): ?string => $state === null || $state === 0 ? null : 'danger'),
            ])
            ->defaultSort('opened_at', 'desc')
            ->filters([
                SelectFilter::make('register_id')->label('Caja')->relationship('register', 'name'),
            ])
            ->recordActions([ViewAction::make()])
            ->emptyStateHeading('Todavia no hay turnos')
            ->emptyStateDescription('Los turnos se abren en la caja y llegan solos.');
    }

    public static function infolist(Schema $schema): Schema
    {
        $zone = app(Tenant::class)->timezone();
        $components = [];

        foreach (PaymentMethod::cases() as $method) {
            $components[] = Section::make($method->label())
                ->columns(3)
                ->schema([
                    TextEntry::make('expected_'.$method->value)
                        ->label('Esperado')
                        ->state(fn (Shift $record): string => self::money(ShiftLedger::for($record)->expected($method))),
                    TextEntry::make('counted_'.$method->value)
                        ->label('Contado')
                        ->state(fn (Shift $record): string => self::money(ShiftLedger::for($record)->counted($record, $method))),
                    TextEntry::make('difference_'.$method->value)
                        ->label('Diferencia')
                        ->state(fn (Shift $record): string => self::money(ShiftLedger::for($record)->difference($record, $method))),
                ]);
        }

        return $schema->components([
            Grid::make(4)->schema([
                TextEntry::make('register.name')->label('Caja'),
                TextEntry::make('opened_at')->label('Abierto')->dateTime('d/m/Y H:i', $zone),
                TextEntry::make('opener.name')->label('Abrio')->placeholder('—'),
                TextEntry::make('closer.name')->label('Cerro')->placeholder('Sigue abierto'),
                TextEntry::make('opening_cash')->label('Base')->formatStateUsing(fn (int $state): string => self::money($state)),
                TextEntry::make('cash_in')->label('Entradas')->state(fn (Shift $record): string => self::money(ShiftLedger::for($record)->cashIn)),
                TextEntry::make('cash_out')->label('Salidas')->state(fn (Shift $record): string => self::money(ShiftLedger::for($record)->cashOut)),
                TextEntry::make('sales')->label('Ventas')->state(fn (Shift $record): string => self::money(ShiftLedger::for($record)->totalSales())),
            ])->columnSpanFull(),
            ...$components,
            RepeatableEntry::make('cashMovements')
                ->label('Movimientos de efectivo')
                ->placeholder('Sin movimientos')
                ->columns(4)
                ->columnSpanFull()
                ->schema([
                    TextEntry::make('occurred_at')->label('Hora')->dateTime('H:i', $zone),
                    TextEntry::make('direction')->label('Tipo')->formatStateUsing(fn (CashMovement $record): string => $record->direction->label()),
                    TextEntry::make('amount')->label('Valor')->formatStateUsing(fn (int $state): string => self::money($state)),
                    TextEntry::make('reason')->label('Motivo'),
                ]),
        ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListShifts::route('/'),
            'view' => ViewShift::route('/{record}'),
        ];
    }
}
