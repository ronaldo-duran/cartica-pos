<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\Register;
use App\Models\User;

/**
 * Solo el dueno del mismo comercio. El scope ya filtra; la Policy es la
 * segunda cerradura (RNF-001-02).
 */
final class RegisterPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, Register $register): bool
    {
        return $user->merchant_id === $register->merchant_id;
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function update(User $user, Register $register): bool
    {
        return $user->merchant_id === $register->merchant_id;
    }

    public function delete(User $user, Register $register): bool
    {
        return false;
    }
}
