<?php

declare(strict_types=1);

use App\Filament\Resources\Merchants\Pages\EditMerchant;
use App\Filament\Resources\Products\Pages\EditProduct;
use App\Models\Category;
use App\Models\Merchant;
use App\Models\Product;
use App\Models\User;
use App\Support\Menu\MenuVersion;
use App\Support\Photos\PhotoStore;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use Livewire\Livewire;

/*
| Fotos de producto y logo: se suben en el POS y viajan a Cartica
| (PA-002-01, spec 008).
*/

beforeEach(function (): void {
    Storage::fake('public');
});

it('recodifica a WebP, reduce el tamano y pone nombre aleatorio', function (): void {
    $file = UploadedFile::fake()->createWithContent('mi-foto.php.png', test_photo(2400, 1200));

    $path = PhotoStore::store($file, 'photos');
    $saved = (string) Storage::disk('public')->get($path);
    $size = getimagesizefromstring($saved);

    expect($path)->toMatch('#^photos/[0-9a-z]{26}\.webp$#')
        ->and($size)->not->toBeFalse()
        ->and($size[2] ?? null)->toBe(IMAGETYPE_WEBP)
        ->and([$size[0] ?? 0, $size[1] ?? 0])->toBe([1200, 600])
        ->and(PhotoStore::url($path))->toEndWith('/storage/'.$path)
        ->and(PhotoStore::url(null))->toBeNull();
});

it('rechaza lo que no es foto aunque diga que si', function (string $bytes): void {
    expect(fn () => PhotoStore::store(UploadedFile::fake()->createWithContent('foto.jpg', $bytes), 'photos', 'photo_path'))
        ->toThrow(ValidationException::class);
    expect(Storage::disk('public')->allFiles())->toBe([]);
})->with([
    'php' => ['<?php echo "hola"; ?>'],
    'gif' => [base64_decode('R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7', true)],
    'vacio' => [''],
    'png roto' => [substr(test_photo(), 0, 60)],
]);

it('rechaza una foto de mas de 5 MB', function (): void {
    expect(fn () => PhotoStore::storeBytes(str_repeat('a', PhotoStore::MAX_BYTES + 1), 'photos'))
        ->toThrow(ValidationException::class);
});

describe('panel', function (): void {
    beforeEach(function (): void {
        $this->merchant = Merchant::factory()->create();
        $this->owner = User::factory()->for($this->merchant)->create();
        app(Tenant::class)->forget();
        Filament::setCurrentPanel('panel');
        $this->actingAs($this->owner);
    });

    it('el producto lleva foto y la vieja se borra', function (): void {
        $product = Product::factory()->for(Category::factory()->for($this->merchant))->create(['merchant_id' => $this->merchant->id]);

        Livewire::test(EditProduct::class, ['record' => $product->id])
            ->set('data.photo_path', [UploadedFile::fake()->createWithContent('pizza.png', test_photo())])
            ->call('save')
            ->assertHasNoFormErrors();

        $first = (string) $product->fresh()?->photo_path;
        expect($first)->toStartWith('photos/')->toEndWith('.webp')
            ->and(Storage::disk('public')->exists($first))->toBeTrue();

        $product->fresh()?->update(['photo_path' => PhotoStore::storeBytes(test_photo(), 'photos')]);
        expect(Storage::disk('public')->exists($first))->toBeFalse();

        $second = (string) $product->fresh()?->photo_path;
        $product->fresh()?->delete();
        expect(Storage::disk('public')->exists($second))->toBeFalse();
    });

    it('el logo del comercio sube la version de la carta', function (): void {
        $version = MenuVersion::current($this->merchant->id);

        Livewire::test(EditMerchant::class, ['record' => $this->merchant->id])
            ->set('data.logo_path', [UploadedFile::fake()->createWithContent('logo.png', test_photo())])
            ->call('save')
            ->assertHasNoFormErrors();

        expect((string) $this->merchant->fresh()?->logo_path)->toStartWith('logos/')
            ->and(MenuVersion::current($this->merchant->id))->toBe($version + 1);

        $this->merchant->fresh()?->update(['name' => 'Otro nombre']);
        expect(MenuVersion::current($this->merchant->id))->toBe($version + 1);
    });
});
