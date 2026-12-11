<?php

declare(strict_types=1);

namespace App\Filament\Pages;

use App\Enums\OrderKind;
use App\Enums\PaymentMethod;
use App\Filament\Resources\Shifts\ShiftResource;
use App\Models\Register;
use App\Support\Reports\ReportCsv;
use App\Support\Reports\ReportRange;
use App\Support\Reports\SalesReport;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Carbon\CarbonImmutable;
use Filament\Actions\Action;
use Filament\Actions\ActionGroup;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\ToggleButtons;
use Filament\Infolists\Components\RepeatableEntry;
use Filament\Infolists\Components\RepeatableEntry\TableColumn;
use Filament\Infolists\Components\TextEntry;
use Filament\Pages\Dashboard as BaseDashboard;
use Filament\Pages\Dashboard\Concerns\HasFiltersForm;
use Filament\Schemas\Components\Callout;
use Filament\Schemas\Components\Grid;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Inicio del panel: las ventas del dueno (spec 007). Por defecto muestra hoy
 * en la zona del comercio, para responder "cuanto vendi" de una.
 */
class Dashboard extends BaseDashboard
{
    use HasFiltersForm;

    /** Filas visibles por tabla; el CSV trae todo. */
    private const ROWS = 30;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedChartBar;

    protected static ?string $navigationLabel = 'Ventas';

    protected static ?string $title = 'Ventas';

    private ?SalesReport $report = null;

    public function filtersForm(Schema $schema): Schema
    {
        $today = CarbonImmutable::now($this->zone())->toDateString();

        return $schema->components([
            DatePicker::make('from')->label('Desde')->default($today)->maxDate($today)->native(false)->displayFormat('d/m/Y'),
            DatePicker::make('to')->label('Hasta')->default($today)->maxDate($today)->native(false)->displayFormat('d/m/Y'),
            Select::make('register')
                ->label('Caja')
                ->placeholder('Todas')
                ->options(fn (): array => Register::query()->orderBy('name')->pluck('name', 'id')->all()),
            ToggleButtons::make('sort')
                ->label('Productos por')
                ->options(['units' => 'Unidades', 'value' => 'Valor'])
                ->default('units')
                ->inline(),
        ]);
    }

    public function report(): SalesReport
    {
        if ($this->report === null) {
            $filters = $this->filters ?? [];
            $today = CarbonImmutable::now($this->zone())->toDateString();
            $from = is_string($filters['from'] ?? null) ? substr($filters['from'], 0, 10) : $today;
            $to = is_string($filters['to'] ?? null) ? substr($filters['to'], 0, 10) : $from;
            if ($to < $from) {
                [$from, $to] = [$to, $from];
            }
            $register = is_string($filters['register'] ?? null) && $filters['register'] !== '' ? $filters['register'] : null;

            $this->report = SalesReport::for(new ReportRange($from, $to, $this->zone(), $register));
        }

        return $this->report;
    }

    public function updatedFilters(): void
    {
        $this->report = null;
    }

    protected function getHeaderActions(): array
    {
        return [
            ActionGroup::make([
                Action::make('csv-orders')
                    ->label('Pedidos cobrados')
                    ->action(fn (): StreamedResponse => ReportCsv::orders($this->report())),
                Action::make('csv-products')
                    ->label('Productos y adicionales')
                    ->action(fn (): StreamedResponse => ReportCsv::products($this->report())),
                Action::make('csv-control')
                    ->label('Control y cierres')
                    ->action(fn (): StreamedResponse => ReportCsv::control($this->report())),
            ])
                ->label('Descargar CSV')
                ->icon(Heroicon::OutlinedArrowDownTray)
                ->button(),
        ];
    }

    public function content(Schema $schema): Schema
    {
        return $schema->components([
            $this->getFiltersFormContentComponent(),
            Grid::make(1)->schema(fn (): array => $this->sections()),
        ]);
    }

    /**
     * @return array<\Filament\Schemas\Components\Component|\Filament\Infolists\Components\Entry>
     */
    private function sections(): array
    {
        $report = $this->report();
        $money = ShiftResource::money(...);
        $sort = ($this->filters['sort'] ?? 'units') === 'value' ? 'value' : 'units';

        $methods = [];
        foreach (PaymentMethod::cases() as $method) {
            $methods[] = TextEntry::make('method_'.$method->value)->label($method->label())->state($money($report->byMethod[$method->value]));
        }
        $kinds = [];
        foreach (OrderKind::cases() as $kind) {
            $kinds[] = TextEntry::make('kind_'.$kind->value)->label($kind->label())->state($money($report->byKind[$kind->value]));
        }
        $hours = [];
        foreach ($report->byHour as $hour => $amount) {
            if ($amount > 0) {
                $hours[] = ['hour' => sprintf('%02d:00', $hour), 'amount' => $money($amount)];
            }
        }

        return [
            ...($report->unsynced === [] ? [] : [
                Callout::make('Puede que falten ventas')
                    ->description('Estas cajas no han sincronizado hace rato: '.implode(', ', $report->unsynced).'. Las cifras se completan cuando suban lo pendiente.')
                    ->warning(),
            ]),
            Section::make('Resumen · '.$report->range->label())->columns(['default' => 2, 'md' => 4])->schema([
                TextEntry::make('total')->label('Ventas')->state($money($report->total))->size('lg')->weight('bold'),
                TextEntry::make('count')->label('Pedidos')->state((string) $report->count),
                TextEntry::make('average')->label('Ticket promedio')->state($money($report->average())),
                TextEntry::make('days')->label('Dias')->state((string) $report->range->days()),
            ]),
            Section::make('Por medio de pago')->columns(['default' => 2, 'md' => 3])->schema($methods),
            Section::make('Por tipo de pedido')->columns(['default' => 2, 'md' => 4])->schema($kinds),
            Section::make('Por hora')->collapsible()->schema([
                $this->table('hours', 'Ventas por hora', $hours, ['hour' => 'Hora', 'amount' => 'Ventas'], 'Sin ventas'),
            ]),
            Section::make('Productos')->collapsible()->schema([
                $this->table('products', $sort === 'value' ? 'Por valor vendido' : 'Por unidades', $this->priced($report->productsBy($sort)), ['name' => 'Producto', 'units' => 'Unidades', 'value' => 'Valor'], 'Sin ventas'),
                $this->table('modifiers', 'Adicionales', $this->priced($report->modifiers), ['name' => 'Adicional', 'units' => 'Unidades', 'value' => 'Valor'], 'Sin adicionales'),
            ]),
            Section::make('Control')->collapsible()->schema([
                $this->table('control', 'Anulaciones, descuentos, items quitados y movimientos de efectivo', $report->control, ['at' => 'Hora', 'register' => 'Caja', 'staff' => 'Quien', 'kind' => 'Que', 'detail' => 'Detalle', 'reason' => 'Motivo'], 'Nada que revisar'),
            ]),
            Section::make('Cierres de caja')->collapsible()->schema([
                $this->table('closings', 'Turnos cerrados', array_map(fn (array $r): array => [
                    ...$r,
                    'expected' => $money($r['expected']),
                    'counted' => $money($r['counted']),
                    'difference' => $money($r['difference']),
                ], $report->closings), ['closed_at' => 'Cerrado', 'register' => 'Caja', 'closer' => 'Cerro', 'expected' => 'Esperado', 'counted' => 'Contado', 'difference' => 'Diferencia'], 'Sin cierres en el rango'),
            ]),
        ];
    }

    /**
     * Tabla de solo lectura con las primeras filas.
     *
     * @param  list<array<string, string|int>>  $rows
     * @param  array<string, string>  $columns  llave => encabezado
     */
    private function table(string $name, string $label, array $rows, array $columns, string $empty): RepeatableEntry
    {
        $headers = [];
        $entries = [];
        foreach ($columns as $key => $header) {
            $headers[] = TableColumn::make($header);
            $entries[] = TextEntry::make($key);
        }

        return RepeatableEntry::make($name)
            ->label($label)
            ->state(array_slice($rows, 0, self::ROWS))
            ->placeholder($empty)
            ->table($headers)
            ->schema($entries)
            ->columnSpanFull();
    }

    /**
     * @param  list<array{name: string, units: int, value: int}>  $rows
     * @return list<array{name: string, units: int, value: string}>
     */
    private function priced(array $rows): array
    {
        return array_map(fn (array $r): array => [...$r, 'value' => ShiftResource::money($r['value'])], $rows);
    }

    private function zone(): string
    {
        return app(Tenant::class)->timezone();
    }
}
