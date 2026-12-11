<?php

declare(strict_types=1);

namespace App\Policies;

use App\Models\RejectedEvent;
use App\Models\User;

/**
 * Solo lectura para el dueno del mismo comercio: los eventos no se crean,
 * editan ni borran desde el panel (ADR 0002).
 */
final class RejectedEventPolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    public function view(User $user, RejectedEvent $rejectedEvent): bool
    {
        return $user->merchant_id === $rejectedEvent->merchant_id;
    }

    public function create(User $user): bool
    {
        return false;
    }

    public function update(User $user, RejectedEvent $rejectedEvent): bool
    {
        return false;
    }

    public function delete(User $user, RejectedEvent $rejectedEvent): bool
    {
        return false;
    }
}
