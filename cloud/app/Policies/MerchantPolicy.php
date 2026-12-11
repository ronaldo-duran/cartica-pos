<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\Merchant;
use App\Models\User;

/**
 * Solo el dueno del mismo comercio. El scope ya filtra; la Policy es la
 * segunda cerradura (RNF-001-02).
 */
final class MerchantPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, Merchant $merchant): bool
    {
        return $user->merchant_id === $merchant->id;
    }

    public function create(User $user): bool
    {
        return false;
    }

    public function update(User $user, Merchant $merchant): bool
    {
        return $user->merchant_id === $merchant->id;
    }

    public function delete(User $user, Merchant $merchant): bool
    {
        return false;
    }
}
