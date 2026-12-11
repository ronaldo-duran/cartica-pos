<?php

declare(strict_types=1);

namespace App\Filament\Resources\StaffMembers\Pages;

use App\Actions\Staff\ChangeStaffPin;
use App\Filament\Resources\StaffMembers\StaffMemberResource;
use App\Models\StaffMember;
use Filament\Resources\Pages\EditRecord;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class EditStaffMember extends EditRecord
{
    protected static string $resource = StaffMemberResource::class;

    /**
     * @param  array<string, mixed>  $data
     */
    protected function handleRecordUpdate(Model $record, array $data): Model
    {
        /** @var StaffMember $record */
        $state = $this->form->getRawState();
        $pin = is_array($state) ? ($state['pin'] ?? null) : null;

        // Al reactivar, el PIN viejo pudo pasar a otra persona mientras tanto,
        // y con solo hashes no hay como saberlo: se pide uno nuevo.
        if (! $record->is_active && ($data['is_active'] ?? false) === true && (! is_string($pin) || $pin === '')) {
            throw ValidationException::withMessages(['data.pin' => 'Para reactivar a esta persona asignale un PIN nuevo.']);
        }

        DB::transaction(function () use ($record, $data, $pin): void {
            $record->fill($data)->save();

            if (is_string($pin) && $pin !== '') {
                try {
                    app(ChangeStaffPin::class)->handle($record, $pin);
                } catch (ValidationException $exception) {
                    throw ValidationException::withMessages(['data.pin' => $exception->errors()['pin'] ?? []]);
                }
            }
        });

        return $record;
    }
}
