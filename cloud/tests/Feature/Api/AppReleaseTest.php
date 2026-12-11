<?php

declare(strict_types=1);

use App\Enums\RegisterPlatform;
use App\Models\AppRelease;
use App\Models\Register;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;

/*
| Publicar versiones, descargarlas y avisar a las cajas (spec 009).
*/

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 15:00:00');
    Storage::fake('local');
    $this->dir = sys_get_temp_dir().'/pos-release-'.bin2hex(random_bytes(4));
    mkdir($this->dir);
});

afterEach(function (): void {
    array_map('unlink', glob($this->dir.'/*') ?: []);
    rmdir($this->dir);
});

function release_file(string $dir, string $name, string $content = 'APK de prueba'): string
{
    file_put_contents($dir.'/'.$name, $content);

    return $dir.'/'.$name;
}

it('publica una version con su huella (RF-009-01)', function (): void {
    $file = release_file($this->dir, 'app-release.apk');

    $this->artisan('pos:release', ['platform' => 'android', 'app_version' => '0.4.0', 'file' => $file, '--min' => '0.2.0', '--notes' => 'Impresion'])
        ->expectsOutputToContain('Publicada Android 0.4.0 (minima 0.2.0)')
        ->expectsOutputToContain(hash('sha256', 'APK de prueba'))
        ->assertSuccessful();

    $release = AppRelease::query()->sole();
    expect($release->platform)->toBe(RegisterPlatform::Android)
        ->and($release->sha256)->toBe(hash('sha256', 'APK de prueba'))
        ->and($release->size)->toBe(13)
        ->and($release->file_name)->toBe('cartica-pos-0.4.0.apk')
        ->and($release->notes)->toBe('Impresion');
    Storage::disk('local')->assertExists('releases/android/cartica-pos-0.4.0.apk');

    // La siguiente hereda la minima si no se dice otra.
    $this->artisan('pos:release', ['platform' => 'android', 'app_version' => '0.5.0', 'file' => $file])->assertSuccessful();
    expect(AppRelease::latestFor(RegisterPlatform::Android)?->min_version)->toBe('0.2.0');
});

it('rechaza publicaciones invalidas', function (array $args, string $message): void {
    $apk = release_file($this->dir, 'a.apk');
    release_file($this->dir, 'a.exe');
    AppRelease::query()->create([
        'platform' => 'android', 'version' => '0.3.0', 'min_version' => '0.1.0', 'path' => 'x', 'file_name' => 'x.apk',
        'sha256' => str_repeat('a', 64), 'size' => 1, 'published_at' => now(),
    ]);

    $args = array_map(fn (string $v): string => str_replace('DIR', $this->dir, $v), $args);
    $this->artisan('pos:release', $args)->expectsOutputToContain($message)->assertFailed();
    expect(AppRelease::query()->count())->toBe(1)
        ->and($apk)->toBeFile();
})->with([
    'plataforma' => [['platform' => 'ios', 'app_version' => '1.0.0', 'file' => 'DIR/a.apk'], 'android o windows'],
    'version' => [['platform' => 'android', 'app_version' => '1.0', 'file' => 'DIR/a.apk'], 'forma 1.2.3'],
    'minima' => [['platform' => 'android', 'app_version' => '1.0.0', 'file' => 'DIR/a.apk', '--min' => 'x'], 'minima debe tener'],
    'minima mayor' => [['platform' => 'android', 'app_version' => '1.0.0', 'file' => 'DIR/a.apk', '--min' => '2.0.0'], 'no puede ser mayor'],
    'repetida' => [['platform' => 'android', 'app_version' => '0.3.0', 'file' => 'DIR/a.apk'], 'igual o mayor'],
    'archivo' => [['platform' => 'android', 'app_version' => '1.0.0', 'file' => 'DIR/no.apk'], 'No encuentro'],
    'extension' => [['platform' => 'windows', 'app_version' => '1.0.0', 'file' => 'DIR/a.apk'], 'debe ser .exe'],
]);

it('muestra la pagina de descarga y entrega el archivo', function (): void {
    $this->get('/descargar')->assertOk()->assertSee('Todavia no hay una version publicada')->assertSee('Play Protect');

    $this->artisan('pos:release', ['platform' => 'windows', 'app_version' => '0.4.0', 'file' => release_file($this->dir, 'setup.exe', 'EXE')])->assertSuccessful();

    $this->get('/descargar')->assertOk()
        ->assertSee('Descargar version 0.4.0')
        ->assertSee(hash('sha256', 'EXE'))
        ->assertSee('Ejecutar de todas formas')
        ->assertHeader('Content-Security-Policy');

    $download = $this->get('/descargar/windows/0.4.0')->assertOk()
        ->assertHeader('X-Content-SHA256', hash('sha256', 'EXE'))
        ->assertDownload('cartica-pos-0.4.0.exe');
    expect($download->streamedContent())->toBe('EXE');

    $this->get('/descargar/windows/9.9.9')->assertNotFound();
    $this->get('/descargar/linux/0.4.0')->assertNotFound();
    Storage::disk('local')->delete('releases/windows/cartica-pos-0.4.0.exe');
    $this->get('/descargar/windows/0.4.0')->assertNotFound();
});

it('limita las descargas por IP', function (): void {
    config()->set('security.rate_limits.downloads', 2);

    $this->get('/descargar/android/1.0.0')->assertNotFound();
    $this->get('/descargar/android/1.0.0')->assertNotFound();
    $this->get('/descargar/android/1.0.0')->assertTooManyRequests();
});

it('le dice a la caja la ultima version y la minima (RF-009-03)', function (): void {
    $token = 'crt_'.str_repeat('v', 40);
    Register::factory()->linkedWith($token)->create(['platform' => RegisterPlatform::Windows]);

    $this->withToken($token)->getJson('/api/v1/app-version')->assertOk()
        ->assertExactJson(['platform' => 'windows', 'min_version' => '0.1.0', 'latest' => null]);

    $this->artisan('pos:release', ['platform' => 'windows', 'app_version' => '0.3.0', 'file' => release_file($this->dir, 'a.exe'), '--min' => '0.2.0', '--notes' => 'Nueva'])->assertSuccessful();
    $this->artisan('pos:release', ['platform' => 'android', 'app_version' => '0.9.0', 'file' => release_file($this->dir, 'a.apk'), '--min' => '0.9.0'])->assertSuccessful();

    $json = $this->withToken($token)->getJson('/api/v1/app-version')->assertOk()->json();
    expect(json_shape($json))->toBe(json_shape(contract_example('app-version')))
        ->and($json['min_version'])->toBe('0.2.0')
        ->and($json['latest']['version'])->toBe('0.3.0')
        ->and($json['latest']['url'])->toEndWith('/descargar/windows/0.3.0');

    $this->withToken($token)->getJson('/api/v1/ping')->assertJsonPath('min_app_version', '0.2.0');

    // La minima de la ultima version bloquea los eventos de cajas viejas (CA-009-02).
    $this->withToken($token)->postJson('/api/v1/events', ['sent_at' => now()->toIso8601ZuluString(), 'events' => []], ['X-App-Version' => '0.1.5'])
        ->assertStatus(426)
        ->assertExactJson(['error' => 'app_outdated', 'min_app_version' => '0.2.0']);
});

it('ordena por numero de version, no por fecha', function (): void {
    foreach (['0.10.0', '0.9.0'] as $version) {
        AppRelease::query()->create([
            'platform' => 'android', 'version' => $version, 'min_version' => '0.1.0', 'path' => 'x', 'file_name' => 'x.apk',
            'sha256' => str_repeat('a', 64), 'size' => 1, 'published_at' => now(),
        ]);
        Carbon::setTestNow(now()->addHour());
    }

    expect(AppRelease::latestFor(RegisterPlatform::Android)?->version)->toBe('0.10.0')
        ->and(AppRelease::minimumFor(null))->toBe('0.1.0')
        ->and(RegisterPlatform::Windows->label())->toBe('Windows');
});
