<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * Forma del lote (RF-004-03). Cada evento se valida aparte en
 * `IngestEvents`, para que uno malo no tumbe a los demas (RF-004-06).
 */
final class UploadEventsRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'sent_at' => ['required', 'date'],
            'events' => ['required', 'array', 'list', 'min:1', 'max:'.config()->integer('pos.events_per_batch')],
            'events.*' => ['array'],
        ];
    }
}
