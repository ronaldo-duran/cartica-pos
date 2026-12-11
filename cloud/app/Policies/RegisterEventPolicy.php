<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\RegisterEvent;
use App\Models\User;

/**
 * Solo lectura para el dueno del mismo comercio: los eventos no se crean,
 * editan ni borran desde el panel (ADR 0002).
 */
final class RegisterEventPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, RegisterEvent $registerEvent): bool
    {
        return $user->merchant_id === $registerEvent->merchant_id;
    }

    public function create(User $user): bool
    {
        return false;
    }

    public function update(User $user, RegisterEvent $registerEvent): bool
    {
        return false;
    }

    public function delete(User $user, RegisterEvent $registerEvent): bool
    {
        return false;
    }
}
