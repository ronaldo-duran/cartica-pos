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
