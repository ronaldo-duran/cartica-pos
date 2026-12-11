<?php

declare(strict_types=1);

use App\Actions\Registers\GenerateLinkCode;
use App\Models\Register;
use App\Models\StaffMember;

/*
| Las respuestas tienen la misma forma que los ejemplos del contrato
| (docs/contracts/examples), que tambien usa la app en sus pruebas.
*/

/**
 * Forma de un valor JSON: tipos y claves, sin los valores.
 */
function json_shape(mixed $value): mixed
{
    if (is_array($value)) {
        if (array_is_list($value)) {
            return $value === [] ? [] : [json_shape($value[0])];
        }

        $shape = [];
        foreach ($value as $key => $item) {
            $shape[$key] = json_shape($item);
        }
        ksort($shape);

        return $shape;
    }

    return get_debug_type($value);
}

function contract_example(string $name): mixed
{
    return json_decode((string) file_get_contents(base_path('../docs/contracts/examples/'.$name.'.json')), true);
}

it('responde la vinculacion con la forma del contrato', function (): void {
    $register = Register::factory()->create();
    StaffMember::factory()->for($register->merchant)->create();
    $code = app(GenerateLinkCode::class)->handle($register);

    $json = $this->postJson('/api/v1/registers/link', [
        'code' => $code, 'device_name' => 'PC', 'platform' => 'windows', 'app_version' => '0.1.0',
    ])->json();

    expect(json_shape($json))->toBe(json_shape(contract_example('link-response')));
});

it('responde bootstrap y ping con la forma del contrato', function (): void {
    $token = 'crt_'.str_repeat('c', 40);
    $register = Register::factory()->linkedWith($token)->create();
    StaffMember::factory()->for($register->merchant)->create();

    expect(json_shape($this->withToken($token)->getJson('/api/v1/bootstrap')->json()))
        ->toBe(json_shape(contract_example('bootstrap')))
        ->and(json_shape($this->withToken($token)->getJson('/api/v1/ping')->json()))
        ->toBe(json_shape(contract_example('ping')));
});

it('responde la caja revocada con la forma del contrato', function (): void {
    $token = 'crt_'.str_repeat('d', 40);
    Register::factory()->linkedWith($token)->revoked()->create();

    expect($this->withToken($token)->getJson('/api/v1/ping')->json())
        ->toBe(contract_example('error-register-revoked'));
});
