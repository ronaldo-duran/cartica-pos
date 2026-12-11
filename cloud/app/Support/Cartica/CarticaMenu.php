<?php

declare(strict_types=1);

namespace App\Support\Cartica;

use App\Models\Category;
use App\Models\Merchant;
use App\Models\ModifierGroup;
use App\Models\ModifierOption;
use App\Models\Product;
use App\Support\Menu\MenuVersion;
use App\Support\Photos\PhotoStore;

/**
 * La carta del POS en el formato de Cartica (RF-008-03, RF-008-05). Cada
 * elemento lleva su `external_id`, que es el ULID del POS. Solo viaja la
 * carta: nada de ventas ni clientes (seccion 8).
 */
final class CarticaMenu
{
    /**
     * @return array{version: int, logo_url: string|null, categories: list<array<string, mixed>>}
     */
    public static function payload(string $merchantId): array
    {
        $categories = Category::query()->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->where('is_active', true)
            ->orderBy('position')->orderBy('name')
            ->get();

        $products = Product::query()->withoutGlobalScopes()
            ->where('merchant_id', $merchantId)
            ->where('is_active', true)
            ->whereIn('category_id', $categories->modelKeys())
            ->with(['modifierGroups' => fn ($query) => $query->withoutGlobalScopes(), 'modifierGroups.options' => fn ($query) => $query->withoutGlobalScopes()->where('is_active', true)])
            ->orderBy('position')->orderBy('name')
            ->get();
        $byCategory = [];
        foreach ($products as $product) {
            $byCategory[$product->category_id][] = $product;
        }

        $list = [];
        foreach ($categories as $category) {
            $list[] = [
                'external_id' => $category->id,
                'name' => $category->name,
                'position' => $category->position,
                'products' => collect($byCategory[$category->id] ?? [])
                    ->map(fn (Product $product): array => [
                        'external_id' => $product->id,
                        'name' => $product->name,
                        'description' => $product->description,
                        'price' => $product->price,
                        'position' => $product->position,
                        'is_sold_out' => $product->is_sold_out,
                        'photo_url' => PhotoStore::url($product->photo_path),
                        'modifier_groups' => $product->modifierGroups
                            ->map(fn (ModifierGroup $group): array => [
                                'external_id' => $group->id,
                                'name' => $group->name,
                                'min_choices' => $group->min_choices,
                                'max_choices' => $group->max_choices,
                                'options' => $group->options
                                    ->map(fn (ModifierOption $option): array => [
                                        'external_id' => $option->id,
                                        'name' => $option->name,
                                        'price' => $option->price,
                                    ])
                                    ->values()
                                    ->all(),
                            ])
                            ->values()
                            ->all(),
                    ])
                    ->values()
                    ->all(),
            ];
        }

        $logo = Merchant::query()->whereKey($merchantId)->value('logo_path');

        return [
            'version' => MenuVersion::current($merchantId),
            'logo_url' => PhotoStore::url(is_string($logo) ? $logo : null),
            'categories' => $list,
        ];
    }

    /**
     * Productos que Cartica no mostrara por el tope del plan (RF-008-08).
     * Cartica muestra los primeros en el orden de la carta.
     *
     * @return list<string>
     */
    public static function overLimit(string $merchantId, ?int $limit): array
    {
        if ($limit === null) {
            return [];
        }

        $names = [];
        foreach (self::payload($merchantId)['categories'] as $category) {
            /** @var list<array{name: string}> $products */
            $products = $category['products'];
            foreach ($products as $product) {
                $names[] = $product['name'];
            }
        }

        return array_slice($names, $limit);
    }
}
