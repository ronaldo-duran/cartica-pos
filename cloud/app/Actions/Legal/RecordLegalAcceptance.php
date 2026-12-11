<?php

declare(strict_types=1);

namespace App\Actions\Legal;

use App\Models\LegalAcceptance;
use App\Models\User;
use App\Support\Legal\LegalDocuments;

/**
 * Guarda que el dueno acepto los documentos vigentes (RF-001-01): version,
 * hash del texto exacto que vio, IP y fecha.
 */
final readonly class RecordLegalAcceptance
{
    public function handle(User $user, ?string $ipAddress): void
    {
        foreach (LegalDocuments::all() as $document) {
            LegalAcceptance::query()->create([
                'merchant_id' => $user->merchant_id,
                'user_id' => $user->id,
                'document' => $document,
                'version' => LegalDocuments::version(),
                'text_hash' => LegalDocuments::textHash($document),
                'ip_address' => $ipAddress,
                'accepted_at' => now(),
            ]);
        }
    }
}
