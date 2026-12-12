<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Resources;

use App\Models\Category;
use App\Models\Merchant;
use App\Models\ModifierGroup;
use App\Models\ModifierOption;
use App\Models\Product;
use App\Models\Station;
use App\Support\Floor\FloorLayout;
use App\Support\Menu\MenuVersion;
use App\Support\Photos\PhotoStore;

/**
 * La carta completa del comercio en una version (RF-002-06).
 *
 * Va completa y no por diferencias: 300 productos pesan unos 100 KB, y una
 * sola foto entera es lo que deja a la caja aplicar todo o nada
 * (CA-002-02). Solo viajan categorias y productos activos; lo desactivado
 * desaparece de la caja (RF-002-08).
 *
 * Formato en docs/contracts/api-v1.md y examples/menu.json.
 */
final class MenuSnapshot
{
    /**
     * @return array<string, mixed>
     */
    public static function for(string $merchantId, int $since): array
    {
        $version = MenuVersion::current($merchantId);

        if ($since === $version) {
            return ['version' => $version, 'changed' => false];
        }

        $categories = Category::query()->where('is_active', true)->orderBy('position')->orderBy('name')->get();
        $activeCategoryIds = $categories->pluck('id')->all();

        $products = Product::query()
            ->with('modifierGroups:id')
            ->where('is_active', true)
            ->whereIn('category_id', $activeCategoryIds)
            ->orderBy('position')
            ->orderBy('name')
            ->get();

        $groups = ModifierGroup::query()
            ->with(['options' => fn ($query) => $query->where('is_active', true)])
            ->orderBy('name')
            ->get();

        return [
            'version' => $version,
            'changed' => true,
            'stations' => Station::query()->orderBy('position')->orderBy('name')->get()
                ->map(fn (Station $station): array => ['id' => $station->id, 'name' => $station->name])
                ->all(),
            'categories' => $categories
                ->map(fn (Category $category): array => [
                    'id' => $category->id,
                    'name' => $category->name,
                    'position' => $category->position,
                ])
                ->all(),
            'products' => $products
                ->map(fn (Product $product): array => [
                    'id' => $product->id,
                    'category_id' => $product->category_id,
                    'station_id' => $product->station_id,
                    'name' => $product->name,
                    'description' => $product->description,
                    'price' => $product->price,
                    'position' => $product->position,
                    'is_sold_out' => $product->is_sold_out,
                    'sold_out_changed_at' => $product->sold_out_changed_at?->toIso8601ZuluString(),
                    'modifier_group_ids' => $product->modifierGroups->pluck('id')->all(),
                ])
                ->all(),
            'modifier_groups' => $groups
                ->map(fn (ModifierGroup $group): array => [
                    'id' => $group->id,
                    'name' => $group->name,
                    'min_choices' => $group->min_choices,
                    'max_choices' => $group->max_choices,
                    'options' => $group->options
                        ->map(fn (ModifierOption $option): array => [
                            'id' => $option->id,
                            'name' => $option->name,
                            'price' => $option->price,
                        ])
                        ->values()
                        ->all(),
                ])
                ->all(),
            // Plano del restaurante (spec 017). Vacio si el comercio no lo armo.
            'floor' => FloorLayout::export($merchantId, onlyActive: true)['areas'],
            'breb' => self::breb($merchantId),
        ];
    }

    /**
     * Llave, QR y reglas del SMS de Bre-B (spec 014), o null si el comercio
     * no cobra por Bre-B.
     *
     * @return array{key: string|null, qr: string|null, senders: list<string>, phrase: string|null}|null
     */
    private static function breb(string $merchantId): ?array
    {
        $merchant = Merchant::query()->find($merchantId);

        if (! $merchant instanceof Merchant || ($merchant->breb_key === null && $merchant->breb_qr_path === null)) {
            return null;
        }

        return [
            'key' => $merchant->breb_key,
            'qr' => PhotoStore::dataUri($merchant->breb_qr_path),
            'senders' => array_values(array_filter($merchant->breb_senders ?? [], 'is_string')),
            'phrase' => $merchant->breb_phrase,
        ];
    }
}
