<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\Supply;
use App\Models\User;

/**
 * Insumos del propio comercio (spec 016, seccion 8).
 */
final class SupplyPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, Supply $supply): bool
    {
        return $user->merchant_id === $supply->merchant_id;
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function update(User $user, Supply $supply): bool
    {
        return $user->merchant_id === $supply->merchant_id;
    }

    /**
     * Un insumo con movimientos no se borra: se desactiva (RF-016-05).
     */
    public function delete(User $user, Supply $supply): bool
    {
        return $user->merchant_id === $supply->merchant_id && ! $supply->movements()->exists();
    }
}
