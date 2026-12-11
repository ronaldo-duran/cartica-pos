<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\Product;
use App\Models\User;

/**
 * Carta del propio comercio. El scope filtra; la Policy es la segunda
 * cerradura (RNF-001-02).
 */
final class ProductPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, Product $product): bool
    {
        return $user->merchant_id === $product->merchant_id;
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function update(User $user, Product $product): bool
    {
        return $user->merchant_id === $product->merchant_id;
    }

    public function delete(User $user, Product $product): bool
    {
        return $user->merchant_id === $product->merchant_id;
    }

    public function reorder(User $user): bool
    {
        return true;
    }
}
