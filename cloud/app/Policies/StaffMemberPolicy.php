<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\StaffMember;
use App\Models\User;

/**
 * Solo el dueno del mismo comercio. El scope ya filtra; la Policy es la
 * segunda cerradura (RNF-001-02).
 */
final class StaffMemberPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, StaffMember $staffMember): bool
    {
        return $user->merchant_id === $staffMember->merchant_id;
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function update(User $user, StaffMember $staffMember): bool
    {
        return $user->merchant_id === $staffMember->merchant_id;
    }

    public function delete(User $user, StaffMember $staffMember): bool
    {
        return false;
    }
}
