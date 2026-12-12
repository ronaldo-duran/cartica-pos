<?php

declare(strict_types=1);

namespace App\Support\Floor;

use App\Enums\OrderKind;
use App\Enums\OrderStatus;
use App\Models\DiningArea;
use App\Models\DiningTable;
use App\Models\FloorElement;
use App\Models\Order;
use App\Support\Menu\MenuVersion;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

/**
 * El plano del restaurante como un solo documento (spec 017): el editor del
 * panel lo lee y lo guarda entero, en una transaccion (RNF-017-02), y la
 * carta lo lleva a la caja (RF-017-04).
 */
final class FloorLayout
{
    public const int MAX_SIDE = 60;

    public const int MAX_TABLES = 200;

    /**
     * @return array{areas: list<array<string, mixed>>}
     */
    public static function export(string $merchantId, bool $onlyActive = false): array
    {
        $areas = DiningArea::query()->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->with([
                'tables' => fn ($query) => $query->withoutGlobalScopes()->when($onlyActive, fn ($q) => $q->where('is_active', true))->orderBy('name'),
                'elements' => fn ($query) => $query->withoutGlobalScopes()->orderBy('id'),
            ])
            ->orderBy('position')->orderBy('name')
            ->get();

        $list = [];
        foreach ($areas as $area) {
            $tables = [];
            foreach ($area->tables as $table) {
                $tables[] = [
                    'id' => $table->id,
                    'name' => $table->name,
                    'seats' => $table->seats,
                    'shape' => $table->shape,
                    'x' => $table->x,
                    'y' => $table->y,
                    'width' => $table->width,
                    'height' => $table->height,
                    'is_active' => $table->is_active,
                ];
            }
            $elements = [];
            foreach ($area->elements as $element) {
                $elements[] = [
                    'id' => $element->id,
                    'kind' => $element->kind,
                    'label' => $element->label,
                    'x' => $element->x,
                    'y' => $element->y,
                    'width' => $element->width,
                    'height' => $element->height,
                ];
            }
            $list[] = [
                'id' => $area->id,
                'name' => $area->name,
                'width' => $area->width,
                'height' => $area->height,
                'tables' => $tables,
                'elements' => $elements,
            ];
        }

        return ['areas' => $list];
    }

    /**
     * Reemplaza el plano completo. Lo que no venga se borra.
     *
     * @param  array<mixed>  $layout
     */
    public static function save(string $merchantId, array $layout): void
    {
        $data = self::validate($layout);

        DB::transaction(function () use ($merchantId, $data): void {
            $before = DiningTable::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->pluck('name')->all();
            $after = [];
            foreach ($data['areas'] as $area) {
                foreach ($area['tables'] ?? [] as $table) {
                    $after[] = is_string($table['name'] ?? null) ? $table['name'] : '';
                }
            }
            // Una mesa con pedido abierto no se borra ni se renombra (RF-017-03).
            self::guardOpenOrders($merchantId, array_values(array_diff(array_filter($before, 'is_string'), $after)));

            // Los nombres se liberan primero para poder intercambiarlos.
            foreach (DiningTable::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->get(['id']) as $existing) {
                DiningTable::query()->withoutGlobalScopes()->whereKey($existing->id)->update(['name' => '~'.substr($existing->id, -19)]);
            }

            $keepAreas = [];
            $keepTables = [];
            $keepElements = [];

            foreach ($data['areas'] as $position => $area) {
                $model = self::find(DiningArea::class, $merchantId, $area['id'] ?? null) ?? new DiningArea;
                $model->fill(['merchant_id' => $merchantId, 'name' => $area['name'], 'position' => $position, 'width' => $area['width'], 'height' => $area['height']]);
                $model->save();
                $keepAreas[] = $model->id;

                foreach ($area['tables'] ?? [] as $table) {
                    $row = self::find(DiningTable::class, $merchantId, $table['id'] ?? null) ?? new DiningTable;
                    $row->fill([
                        'merchant_id' => $merchantId,
                        'dining_area_id' => $model->id,
                        'name' => $table['name'],
                        'seats' => $table['seats'],
                        'shape' => $table['shape'],
                        'x' => $table['x'],
                        'y' => $table['y'],
                        'width' => $table['width'],
                        'height' => $table['height'],
                        'is_active' => $table['is_active'] ?? true,
                    ]);
                    $row->save();
                    $keepTables[] = $row->id;
                }

                foreach ($area['elements'] ?? [] as $element) {
                    $row = self::find(FloorElement::class, $merchantId, $element['id'] ?? null) ?? new FloorElement;
                    $row->fill([
                        'merchant_id' => $merchantId,
                        'dining_area_id' => $model->id,
                        'kind' => $element['kind'],
                        'label' => $element['label'] ?? null,
                        'x' => $element['x'],
                        'y' => $element['y'],
                        'width' => $element['width'],
                        'height' => $element['height'],
                    ]);
                    $row->save();
                    $keepElements[] = $row->id;
                }
            }

            FloorElement::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->whereNotIn('id', $keepElements)->delete();
            DiningTable::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->whereNotIn('id', $keepTables)->delete();
            DiningArea::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->whereNotIn('id', $keepAreas)->delete();

            MenuVersion::bump($merchantId);
        });
    }

    /**
     * @param  array<mixed>  $layout
     * @return array{areas: list<array{id?: string|null, name: string, width: int, height: int, tables?: list<array<string, mixed>>, elements?: list<array<string, mixed>>}>}
     */
    private static function validate(array $layout): array
    {
        $side = 'integer|min:1|max:'.self::MAX_SIDE;
        $validator = Validator::make($layout, [
            'areas' => 'present|array|max:10',
            'areas.*.id' => 'nullable|string|max:26',
            'areas.*.name' => 'required|string|max:60',
            'areas.*.width' => 'required|integer|min:4|max:'.self::MAX_SIDE,
            'areas.*.height' => 'required|integer|min:4|max:'.self::MAX_SIDE,
            'areas.*.tables' => 'array',
            'areas.*.tables.*.id' => 'nullable|string|max:26',
            'areas.*.tables.*.name' => 'required|string|max:20',
            'areas.*.tables.*.seats' => 'required|integer|min:1|max:40',
            'areas.*.tables.*.shape' => ['required', Rule::in(DiningTable::SHAPES)],
            'areas.*.tables.*.x' => 'required|integer|min:0|max:'.self::MAX_SIDE,
            'areas.*.tables.*.y' => 'required|integer|min:0|max:'.self::MAX_SIDE,
            'areas.*.tables.*.width' => 'required|'.$side,
            'areas.*.tables.*.height' => 'required|'.$side,
            'areas.*.tables.*.is_active' => 'boolean',
            'areas.*.elements' => 'array|max:200',
            'areas.*.elements.*.id' => 'nullable|string|max:26',
            'areas.*.elements.*.kind' => ['required', Rule::in(FloorElement::KINDS)],
            'areas.*.elements.*.label' => 'nullable|string|max:30',
            'areas.*.elements.*.x' => 'required|integer|min:0|max:'.self::MAX_SIDE,
            'areas.*.elements.*.y' => 'required|integer|min:0|max:'.self::MAX_SIDE,
            'areas.*.elements.*.width' => 'required|'.$side,
            'areas.*.elements.*.height' => 'required|'.$side,
        ], [], ['areas.*.tables.*.name' => 'nombre de la mesa']);

        $validator->after(function (\Illuminate\Validation\Validator $validator) use ($layout): void {
            $names = [];
            $count = 0;
            foreach (is_array($layout['areas'] ?? null) ? $layout['areas'] : [] as $a => $area) {
                if (! is_array($area)) {
                    continue;
                }
                $width = is_int($area['width'] ?? null) ? $area['width'] : 0;
                $height = is_int($area['height'] ?? null) ? $area['height'] : 0;
                foreach (['tables', 'elements'] as $kind) {
                    foreach (is_array($area[$kind] ?? null) ? $area[$kind] : [] as $i => $item) {
                        if (! is_array($item)) {
                            continue;
                        }
                        $x = is_int($item['x'] ?? null) ? $item['x'] : 0;
                        $y = is_int($item['y'] ?? null) ? $item['y'] : 0;
                        $w = is_int($item['width'] ?? null) ? $item['width'] : 1;
                        $h = is_int($item['height'] ?? null) ? $item['height'] : 1;
                        if ($x + $w > $width || $y + $h > $height) {
                            $validator->errors()->add("areas.$a.$kind.$i", 'Queda por fuera del salon.');
                        }
                        if ($kind === 'tables') {
                            $count++;
                            $name = is_string($item['name'] ?? null) ? mb_strtolower(trim($item['name'])) : '';
                            if ($name !== '' && isset($names[$name])) {
                                $validator->errors()->add("areas.$a.tables.$i.name", 'Ya hay otra mesa con ese nombre.');
                            }
                            $names[$name] = true;
                        }
                    }
                }
            }
            if ($count > self::MAX_TABLES) {
                $validator->errors()->add('areas', 'Maximo '.self::MAX_TABLES.' mesas.');
            }
        });

        /** @var array{areas: list<array{id?: string|null, name: string, width: int, height: int, tables?: list<array<string, mixed>>, elements?: list<array<string, mixed>>}>} $valid */
        $valid = $validator->validate();

        return $valid;
    }

    /**
     * @template T of DiningArea|DiningTable|FloorElement
     *
     * @param  class-string<T>  $class
     * @return T|null
     */
    private static function find(string $class, string $merchantId, mixed $id): ?object
    {
        if (! is_string($id) || $id === '') {
            return null;
        }

        /** @var T|null $found */
        $found = $class::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->whereKey($id)->first();

        return $found;
    }

    /**
     * @param  list<string>  $names
     */
    private static function guardOpenOrders(string $merchantId, array $names): void
    {
        if ($names === []) {
            return;
        }

        $busy = Order::query()->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->where('kind', OrderKind::Table->value)
            ->where('status', OrderStatus::Open->value)
            ->whereIn('table_label', $names)
            ->pluck('table_label')
            ->all();

        if ($busy !== []) {
            throw ValidationException::withMessages(['areas' => 'La mesa '.implode(', ', array_filter($busy, 'is_string')).' tiene un pedido abierto: desactivala en vez de borrarla.']);
        }
    }
}
