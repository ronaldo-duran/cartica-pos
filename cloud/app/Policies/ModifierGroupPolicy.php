<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\ModifierGroup;
use App\Models\User;

/**
 * Carta del propio comercio. El scope filtra; la Policy es la segunda
 * cerradura (RNF-001-02).
 */
final class ModifierGroupPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, ModifierGroup $modifierGroup): bool
    {
        return $user->merchant_id === $modifierGroup->merchant_id;
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function update(User $user, ModifierGroup $modifierGroup): bool
    {
        return $user->merchant_id === $modifierGroup->merchant_id;
    }

    public function delete(User $user, ModifierGroup $modifierGroup): bool
    {
        return $user->merchant_id === $modifierGroup->merchant_id;
    }

    public function reorder(User $user): bool
    {
        return true;
    }
}
