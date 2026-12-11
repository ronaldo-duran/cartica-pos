<?php

declare(strict_types=1);

namespace App\Support\Cartica;

use App\Models\Category;
use App\Models\ModifierGroup;
use App\Models\Product;
use App\Support\Photos\PhotoStore;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Validation\ValidationException;

/**
 * Trae la carta de Cartica a un POS sin carta (RF-008-02, RF-002-10). Desde
 * ahi la carta nace en el POS (ADR 0004). Las fotos se traen y quedan en el POS.
 */
final class CarticaImport
{
    /**
     * @param  array<string, mixed>  $menu  respuesta de `GET /menu`
     * @return array{categories: int, products: int, groups: int}
     */
    public static function run(string $merchantId, array $menu): array
    {
        if (Product::query()->withoutGlobalScopes()->where('merchant_id', $merchantId)->exists()) {
            throw new CarticaException('El POS ya tiene carta: no se importa encima.', retry: false);
        }

        return DB::transaction(function () use ($merchantId, $menu): array {
            $counts = ['categories' => 0, 'products' => 0, 'groups' => 0];
            /** @var array<string, ModifierGroup> $groups */
            $groups = [];

            foreach (self::list($menu['categories'] ?? null) as $c => $category) {
                $model = Category::query()->create([
                    'merchant_id' => $merchantId,
                    'name' => self::text($category['name'] ?? null, 60, 'Sin nombre'),
                    'position' => is_int($category['position'] ?? null) ? $category['position'] : $c,
                    'is_active' => true,
                ]);
                $counts['categories']++;

                foreach (self::list($category['products'] ?? null) as $p => $product) {
                    $price = $product['price'] ?? null;
                    $item = Product::query()->create([
                        'merchant_id' => $merchantId,
                        'category_id' => $model->id,
                        'name' => self::text($product['name'] ?? null, 120, 'Sin nombre'),
                        'description' => is_string($product['description'] ?? null) ? mb_substr($product['description'], 0, 280) : null,
                        'price' => is_int($price) && $price >= 0 ? $price : 0,
                        'position' => is_int($product['position'] ?? null) ? $product['position'] : $p,
                        'is_active' => ($product['is_active'] ?? true) !== false,
                        'is_sold_out' => false,
                        'photo_path' => self::photo($product['photo_url'] ?? null),
                    ]);
                    $counts['products']++;

                    $ids = [];
                    foreach (self::list($product['modifier_groups'] ?? null) as $group) {
                        // Los grupos compartidos de Cartica (spec 035) se crean una vez.
                        $key = json_encode([$group['name'] ?? '', $group['min_choices'] ?? 0, $group['max_choices'] ?? 1, $group['options'] ?? []]);
                        if (! isset($groups[$key])) {
                            $groups[$key] = self::group($merchantId, $group);
                            $counts['groups']++;
                        }
                        $ids[] = $groups[$key]->id;
                    }
                    $item->modifierGroups()->sync($ids);
                }
            }

            return $counts;
        });
    }

    /**
     * La foto de Cartica se trae y se recodifica: desde aqui la foto vive en
     * el POS. Si no baja, el producto queda sin foto y no se frena la
     * importacion.
     */
    private static function photo(mixed $url): ?string
    {
        if (! is_string($url) || ! str_starts_with($url, 'https://')) {
            return null;
        }

        try {
            $response = Http::timeout(10)->get($url);

            return $response->successful() ? PhotoStore::storeBytes($response->body(), 'photos') : null;
        } catch (ConnectionException|ValidationException) {
            return null;
        }
    }

    /**
     * @param  array<string, mixed>  $group
     */
    private static function group(string $merchantId, array $group): ModifierGroup
    {
        $min = is_int($group['min_choices'] ?? null) ? max(0, $group['min_choices']) : 0;
        $max = is_int($group['max_choices'] ?? null) ? max(1, $group['max_choices']) : 1;
        $model = ModifierGroup::query()->create([
            'merchant_id' => $merchantId,
            'name' => self::text($group['name'] ?? null, 60, 'Adicionales'),
            'min_choices' => min($min, $max),
            'max_choices' => $max,
        ]);

        foreach (self::list($group['options'] ?? null) as $i => $option) {
            $price = $option['price'] ?? null;
            $model->options()->create([
                'merchant_id' => $merchantId,
                'name' => self::text($option['name'] ?? null, 60, 'Opcion'),
                'price' => is_int($price) && $price >= 0 ? $price : 0,
                'position' => $i,
                'is_active' => true,
            ]);
        }

        return $model;
    }

    /**
     * @return list<array<string, mixed>>
     */
    private static function list(mixed $value): array
    {
        if (! is_array($value)) {
            return [];
        }

        $items = [];
        foreach ($value as $item) {
            if (is_array($item)) {
                /** @var array<string, mixed> $item */
                $items[] = $item;
            }
        }

        return $items;
    }

    private static function text(mixed $value, int $max, string $fallback): string
    {
        $text = is_string($value) ? trim($value) : '';

        return $text === '' ? $fallback : mb_substr($text, 0, $max);
    }
}
