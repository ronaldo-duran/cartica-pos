<?php

declare(strict_types=1);

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

pest()->extend(TestCase::class)
    ->use(RefreshDatabase::class)
    ->in('Feature', 'Security');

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

/**
 * Un evento de la caja con la forma del contrato (spec 004).
 *
 * @param  array<string, mixed>  $payload
 * @param  array<string, mixed>  $overrides
 * @return array<string, mixed>
 */
function sync_event(string $type, array $payload, array $overrides = []): array
{
    return array_merge([
        'id' => (string) Illuminate\Support\Str::ulid(),
        'type' => $type,
        'schema_version' => 1,
        'occurred_at' => now()->toIso8601ZuluString(),
        'staff_id' => null,
        'payload' => $payload,
    ], $overrides);
}

/**
 * Sube eventos como la caja del token.
 *
 * @param  list<array<string, mixed>>  $events
 */
function push_events(string $token, array $events): Illuminate\Testing\TestResponse
{
    return test()->withToken($token)->postJson('/api/v1/events', [
        'sent_at' => now()->toIso8601ZuluString(),
        'events' => $events,
    ], ['X-App-Version' => '0.1.0']);
}

/**
 * Bytes de una foto PNG de prueba.
 */
function test_photo(int $width = 40, int $height = 30): string
{
    $image = imagecreatetruecolor($width, $height);
    imagefill($image, 0, 0, (int) imagecolorallocate($image, 200, 60, 20));
    ob_start();
    imagepng($image);

    return (string) ob_get_clean();
}
