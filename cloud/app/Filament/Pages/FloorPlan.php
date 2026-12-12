<?php

declare(strict_types=1);

namespace App\Filament\Pages;

use App\Models\DiningTable;
use App\Models\FloorElement;
use App\Support\Floor\FloorLayout;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Support\Icons\Heroicon;
use Illuminate\Validation\ValidationException;
use UnitEnum;

/**
 * Editor del plano del restaurante (spec 017): salones, mesas y elementos
 * fijos sobre una cuadricula, arrastrando.
 */
class FloorPlan extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedSquares2x2;

    protected static string|UnitEnum|null $navigationGroup = 'Carta';

    protected static ?string $navigationLabel = 'Plano y mesas';

    protected static ?string $title = 'Plano del restaurante';

    protected static ?int $navigationSort = 15;

    protected string $view = 'filament.pages.floor-plan';

    /**
     * @var array{areas: list<array<string, mixed>>}
     */
    public array $plan = ['areas' => []];

    public function mount(): void
    {
        $this->plan = FloorLayout::export($this->merchantId());
    }

    /**
     * @param  array<mixed>  $layout
     */
    public function save(array $layout): void
    {
        try {
            FloorLayout::save($this->merchantId(), $layout);
        } catch (ValidationException $e) {
            Notification::make()->title('No se guardo el plano')->body($e->validator->errors()->first())->danger()->send();

            return;
        }

        $this->plan = FloorLayout::export($this->merchantId());
        $this->dispatch('floor-saved', layout: $this->plan);
        Notification::make()->title('Plano guardado')->body('Las cajas lo ven en la proxima vuelta de la carta.')->success()->send();
    }

    /**
     * @return array<string, mixed>
     */
    protected function getViewData(): array
    {
        return [
            'shapes' => ['square' => 'Cuadrada', 'round' => 'Redonda', 'rect' => 'Rectangular'],
            'kinds' => array_combine(FloorElement::KINDS, ['Pared', 'Barra', 'Puerta', 'Cocina', 'Bano', 'Planta']),
            'maxSide' => FloorLayout::MAX_SIDE,
            'maxTables' => FloorLayout::MAX_TABLES,
            'shapeList' => DiningTable::SHAPES,
        ];
    }

    private function merchantId(): string
    {
        return (string) app(Tenant::class)->merchantId();
    }
}
