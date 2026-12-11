<?php

declare(strict_types=1);

namespace App\Http\Api\V1\Requests;

use App\Enums\RegisterPlatform;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

final class LinkRegisterRequest extends FormRequest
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
            'code' => ['required', 'string', 'max:20'],
            'device_name' => ['required', 'string', 'max:80'],
            'platform' => ['required', Rule::enum(RegisterPlatform::class)],
            'app_version' => ['required', 'string', 'max:20', 'regex:/^\d+\.\d+\.\d+$/'],
        ];
    }
}
