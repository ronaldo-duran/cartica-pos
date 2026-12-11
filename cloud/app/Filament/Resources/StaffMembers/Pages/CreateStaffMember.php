<?php

declare(strict_types=1);

namespace App\Filament\Resources\StaffMembers\Pages;

use App\Actions\Staff\CreateStaffMember as CreateStaffMemberAction;
use App\Enums\StaffRole;
use App\Filament\Resources\StaffMembers\StaffMemberResource;
use Filament\Resources\Pages\CreateRecord;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Validation\ValidationException;

class CreateStaffMember extends CreateRecord
{
    protected static string $resource = StaffMemberResource::class;

    /**
     * @param  array<string, mixed>  $data
     */
    protected function handleRecordCreation(array $data): Model
    {
        $state = $this->form->getRawState();
        $pin = is_array($state) ? ($state['pin'] ?? '') : '';

        try {
            return app(CreateStaffMemberAction::class)->handle(
                name: is_string($data['name'] ?? null) ? $data['name'] : '',
                role: StaffRole::from(is_string($data['role'] ?? null) ? $data['role'] : StaffRole::Cashier->value),
                pin: is_string($pin) ? $pin : '',
            );
        } catch (ValidationException $exception) {
            throw ValidationException::withMessages(['data.pin' => $exception->errors()['pin'] ?? []]);
        }
    }
}
