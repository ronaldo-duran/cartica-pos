<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\Shift;
use App\Models\User;

/**
 * Solo lectura para el dueno del mismo comercio: los turnos se abren y
 * cierran en la caja (spec 006).
 */
final class ShiftPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, Shift $shift): bool
    {
        return $user->merchant_id === $shift->merchant_id;
    }

    public function create(User $user): bool
    {
        return false;
    }

    public function update(User $user, Shift $shift): bool
    {
        return false;
    }

    public function delete(User $user, Shift $shift): bool
    {
        return false;
    }
}
