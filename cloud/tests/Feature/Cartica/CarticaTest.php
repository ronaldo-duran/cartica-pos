<?php

declare(strict_types=1);

use App\Filament\Pages\Cartica;
use App\Jobs\PublishAvailabilityToCartica;
use App\Jobs\PublishMenuToCartica;
use App\Models\CarticaConnection;
use App\Models\Category;
use App\Models\Merchant;
use App\Models\ModifierGroup;
use App\Models\Product;
use App\Models\Register;
use App\Models\User;
use App\Support\Cartica\CarticaClient;
use App\Support\Cartica\CarticaException;
use App\Support\Cartica\CarticaImport;
use App\Support\Cartica\CarticaMenu;
use App\Support\Menu\MenuVersion;
use App\Support\Photos\PhotoStore;
use App\Support\Tenancy\Tenant;
use Filament\Facades\Filament;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Livewire\Livewire;

/*
| Publicar la carta en Cartica (spec 008). Cartica se simula con Http::fake;
| el contrato esta en docs/contracts/cartica-v1.md.
*/

const CARTICA = 'https://cartica.test/api/pos/v1/';

beforeEach(function (): void {
    Carbon::setTestNow('2026-12-11 15:00:00');
    config(['services.cartica.url' => 'https://cartica.test']);
    Http::preventStrayRequests();
    $this->merchant = Merchant::factory()->create();
    $this->owner = User::factory()->for($this->merchant)->create();
    $this->token = 'cdu_'.str_repeat('t', 40);
});

function cartica_merchant(int $status = 200, ?int $limit = null): void
{
    Http::fake([
        CARTICA.'merchant' => Http::response(['id' => '42', 'name' => 'La Esquina', 'menu_url' => 'https://cartica.test/la-esquina', 'product_limit' => $limit], $status),
        CARTICA.'menu' => Http::response(['applied_version' => 1]),
        CARTICA.'link' => Http::response(null, 204),
        CARTICA.'products/*' => Http::response(null, 204),
    ]);
}

function cartica_connect(object $test, ?int $published = 1, ?int $limit = null): CarticaConnection
{
    return CarticaConnection::query()->create([
        'merchant_id' => $test->merchant->id,
        'token' => $test->token,
        'cartica_merchant_id' => '42',
        'cartica_name' => 'La Esquina',
        'menu_url' => 'https://cartica.test/la-esquina',
        'product_limit' => $limit,
        'published_version' => $published,
    ]);
}

function cartica_product(object $test, string $name = 'Pizza hawaiana', int $position = 0): Product
{
    $category = Category::query()->withoutGlobalScopes()->where('merchant_id', $test->merchant->id)->first()
        ?? Category::factory()->for($test->merchant)->create(['name' => 'Pizzas']);

    return Product::factory()->for($category)->create(['merchant_id' => $test->merchant->id, 'name' => $name, 'price' => 32000, 'position' => $position]);
}

function cartica_page(object $test): \Livewire\Features\SupportTesting\Testable
{
    app(Tenant::class)->forget();
    Filament::setCurrentPanel('panel');
    $test->actingAs($test->owner);

    return Livewire::test(Cartica::class);
}

describe('conectar (HU-008-01)', function (): void {
    it('verifica el token contra Cartica y lo guarda cifrado (RF-008-01, RNF-008-01)', function (): void {
        cartica_merchant();

        cartica_page($this)
            ->assertSee('Conectar con Cartica')
            ->set('data.token', '  '.$this->token.'  ')
            ->call('connect')
            ->assertNotified('Conectado con La Esquina');

        $connection = CarticaConnection::query()->withoutGlobalScopes()->sole();
        $raw = DB::table('cartica_connections')->value('token');

        expect($connection->merchant_id)->toBe($this->merchant->id)
            ->and($connection->token)->toBe($this->token)
            ->and($connection->cartica_name)->toBe('La Esquina')
            ->and($connection->published_version)->toBeNull()
            ->and($raw)->not->toContain($this->token)
            ->and($connection->toArray())->not->toHaveKey('token')
            ->and(json_encode($connection))->not->toContain($this->token);

        Http::assertSent(fn (Request $request): bool => $request->url() === CARTICA.'merchant'
            && $request->hasHeader('Authorization', 'Bearer '.$this->token));
    });

    it('no guarda un token que Cartica rechaza', function (): void {
        cartica_merchant(401);

        cartica_page($this)
            ->set('data.token', 'malo')
            ->call('connect')
            ->assertNotified('No se pudo conectar');

        expect(CarticaConnection::query()->withoutGlobalScopes()->count())->toBe(0);
    });

    it('pide el token', function (): void {
        cartica_page($this)->call('connect')->assertHasErrors(['data.token' => 'required']);
    });

    it('sin direccion de Cartica no intenta nada', function (): void {
        config(['services.cartica.url' => '']);
        Http::fake();

        expect(fn () => (new CarticaClient('x'))->merchant())
            ->toThrow(CarticaException::class, 'Falta configurar la direccion de Cartica');
        Http::assertNothingSent();
    });
});

describe('primera publicacion (RF-008-02)', function (): void {
    it('si el POS no tiene carta ofrece traer la de Cartica', function (): void {
        cartica_connect($this, published: null);
        Storage::fake('public');
        Http::fake([
            CARTICA.'menu' => Http::sequence()->push(contract_example('cartica-menu'))->push(['applied_version' => 1]),
            'cartica.example/storage/products/*' => Http::response(test_photo(1600, 900)),
        ]);

        cartica_page($this)
            ->assertSee('Falta la primera publicacion')
            ->assertSee('Puedes traer la de Cartica')
            ->assertActionVisible('import')
            ->assertActionHidden('publish')
            ->callAction('import')
            ->assertNotified('Carta traida: 2 categorias, 3 productos');

        $products = Product::query()->withoutGlobalScopes()->where('merchant_id', $this->merchant->id)->orderBy('name')->get();
        $group = ModifierGroup::query()->withoutGlobalScopes()->where('merchant_id', $this->merchant->id)->sole();

        expect($products->pluck('name')->all())->toBe(['Gaseosa', 'Pizza hawaiana', 'Pizza pepperoni'])
            ->and($products->firstWhere('name', 'Pizza hawaiana')?->price)->toBe(32000)
            ->and($group->options()->withoutGlobalScopes()->count())->toBe(2)
            ->and($group->products()->count())->toBe(2)
            ->and($products->firstWhere('name', 'Gaseosa')?->photo_path)->toBeNull()
            ->and(Storage::disk('public')->exists((string) $products->firstWhere('name', 'Pizza hawaiana')?->photo_path))->toBeTrue()
            ->and(CarticaConnection::query()->withoutGlobalScopes()->sole()->published_version)->toBeGreaterThan(0);
        Http::assertSent(fn (Request $request): bool => $request->method() === 'PUT' && $request->url() === CARTICA.'menu');
    });

    it('una foto que no baja no frena la importacion', function (): void {
        Storage::fake('public');
        Http::fake([
            'fotos.test/404' => Http::response(null, 404),
            'fotos.test/caida' => fn () => throw new Illuminate\Http\Client\ConnectionException('x'),
            'fotos.test/texto' => Http::response('no soy foto'),
        ]);

        $counts = CarticaImport::run($this->merchant->id, ['categories' => [['name' => 'A', 'products' => [
            ['name' => 'Uno', 'price' => 1, 'photo_url' => 'https://fotos.test/404'],
            ['name' => 'Dos', 'price' => 1, 'photo_url' => 'https://fotos.test/caida'],
            ['name' => 'Tres', 'price' => 1, 'photo_url' => 'https://fotos.test/texto'],
            ['name' => 'Cuatro', 'price' => 1, 'photo_url' => 'http://fotos.test/inseguro'],
        ]]]]);

        expect($counts['products'])->toBe(4)
            ->and(Product::query()->withoutGlobalScopes()->whereNotNull('photo_path')->count())->toBe(0);
    });

    it('no importa encima de una carta', function (): void {
        cartica_product($this);

        expect(fn () => CarticaImport::run($this->merchant->id, ['categories' => []]))
            ->toThrow(CarticaException::class, 'ya tiene carta');
    });

    it('importa datos raros sin romperse', function (): void {
        $counts = CarticaImport::run($this->merchant->id, ['categories' => [
            ['name' => '  ', 'products' => [['name' => null, 'price' => -5, 'modifier_groups' => [['min_choices' => 9, 'max_choices' => 0, 'options' => ['x', ['price' => 'a']]]]]]],
            'no es categoria',
        ]]);
        $product = Product::query()->withoutGlobalScopes()->where('merchant_id', $this->merchant->id)->sole();
        $group = ModifierGroup::query()->withoutGlobalScopes()->where('merchant_id', $this->merchant->id)->sole();

        expect($counts)->toBe(['categories' => 1, 'products' => 1, 'groups' => 1])
            ->and($product->name)->toBe('Sin nombre')
            ->and($product->price)->toBe(0)
            ->and([$group->min_choices, $group->max_choices])->toBe([1, 1]);
    });

    it('si ya tiene carta ofrece reemplazar la de Cartica y publica en cola', function (): void {
        cartica_connect($this, published: null);
        cartica_product($this);
        Queue::fake();

        cartica_page($this)
            ->assertSee('Publicar reemplaza la carta')
            ->assertActionHidden('import')
            ->callAction('publish')
            ->assertNotified('Publicando en Cartica');

        Queue::assertPushed(PublishMenuToCartica::class, fn (PublishMenuToCartica $job): bool => $job->merchantId === $this->merchant->id && $job->force);
        expect(CarticaConnection::query()->withoutGlobalScopes()->sole()->published_version)->toBe(0);
    });

    it('antes de la primera publicacion no publica solo', function (): void {
        cartica_connect($this, published: null);
        Queue::fake();

        cartica_product($this)->update(['is_sold_out' => true]);

        Queue::assertNothingPushed();
    });
});

describe('publicar (HU-008-02)', function (): void {
    it('manda la carta completa con external_id y version (RF-008-03, RF-008-05)', function (): void {
        cartica_merchant();
        Storage::fake('public');
        $connection = cartica_connect($this, published: 0);
        $pizza = cartica_product($this);
        $pizza->update(['photo_path' => PhotoStore::storeBytes(test_photo(), 'photos')]);
        $this->merchant->update(['logo_path' => PhotoStore::storeBytes(test_photo(), 'logos')]);
        $group = ModifierGroup::factory()->for($this->merchant)->withOptions(['Queso extra' => 3000])->create(['name' => 'Extras']);
        $pizza->modifierGroups()->sync([$group->id]);
        cartica_product($this, 'Oculta')->update(['is_active' => false]);

        (new PublishMenuToCartica($this->merchant->id))->handle();

        $version = MenuVersion::current($this->merchant->id);
        Http::assertSent(function (Request $request) use ($pizza, $group, $version): bool {
            if ($request->url() !== CARTICA.'menu') {
                return false;
            }
            $body = $request->data();
            /** @var array<string, mixed> $first */
            $first = data_get($body, 'categories.0.products.0', []);
            if ($first === []) {
                return false;
            }

            return $request->method() === 'PUT'
                && $body['version'] === $version
                && count($body['categories'][0]['products']) === 1
                && $first['external_id'] === $pizza->id
                && $first['price'] === 32000
                && str_ends_with((string) $first['photo_url'], $pizza->fresh()?->photo_path ?? 'x')
                && str_contains((string) $body['logo_url'], '/logos/')
                && $first['modifier_groups'][0]['external_id'] === $group->id
                && $first['modifier_groups'][0]['options'][0]['name'] === 'Queso extra';
        });
        expect(json_shape(CarticaMenu::payload($this->merchant->id)))->toEqual(json_shape(contract_example('cartica-menu-publish')))
            ->and($connection->fresh()?->published_version)->toBe($version)
            ->and($connection->fresh()?->published_at?->toDateTimeString())->toBe('2026-12-11 15:00:00');
    });

    it('un cambio de carta sale solo, junto con los que siguen (RNF-008-02)', function (): void {
        cartica_connect($this);
        Queue::fake();

        $product = cartica_product($this);
        $product->update(['price' => 35000]);

        Queue::assertPushed(PublishMenuToCartica::class, fn (PublishMenuToCartica $job): bool => $job->merchantId === $this->merchant->id
            && ! $job->force
            && $job->delay instanceof DateTimeInterface
            && Carbon::instance($job->delay)->diffInSeconds(now()) <= 10);
        expect((new PublishMenuToCartica($this->merchant->id))->uniqueId())->toBe($this->merchant->id);
    });

    it('no vuelve a mandar una version ya publicada', function (): void {
        Http::fake();
        cartica_connect($this, published: 999);

        (new PublishMenuToCartica($this->merchant->id))->handle();

        Http::assertNothingSent();
    });

    it('un comercio sin conexion no publica nada', function (): void {
        Queue::fake();
        Http::fake();

        cartica_product($this)->update(['is_sold_out' => true]);
        (new PublishMenuToCartica($this->merchant->id))->handle();
        (new PublishAvailabilityToCartica($this->merchant->id, 'x', true, now()->toIso8601ZuluString()))->handle();

        Queue::assertNothingPushed();
        Http::assertNothingSent();
    });

    it('el agotado de la caja llega a Cartica al instante (CA-008-01)', function (): void {
        cartica_merchant();
        cartica_connect($this);
        $token = 'crt_'.str_repeat('c', 40);
        Register::factory()->for($this->merchant)->linkedWith($token)->create();
        $pizza = cartica_product($this);

        push_events($token, [sync_event('product.availability_changed', ['product_id' => $pizza->id, 'is_sold_out' => true], ['occurred_at' => now()->subSeconds(5)->toIso8601ZuluString()])])->assertOk();

        Http::assertSent(fn (Request $request): bool => $request->method() === 'PUT'
            && $request->url() === CARTICA.'products/'.$pizza->id.'/availability'
            && $request['is_sold_out'] === true
            && $request['changed_at'] === '2026-12-11T14:59:55Z');
    });

    it('el agotado del panel tambien sale', function (): void {
        Queue::fake();
        cartica_connect($this);
        $pizza = cartica_product($this);
        Queue::fake();

        $pizza->update(['is_sold_out' => true]);
        $pizza->update(['name' => 'Pizza']);

        Queue::assertPushed(PublishAvailabilityToCartica::class, 1);
        Queue::assertPushed(PublishAvailabilityToCartica::class, fn (PublishAvailabilityToCartica $job): bool => $job->productId === $pizza->id && $job->soldOut);
    });

    it('un producto que Cartica aun no conoce no es error', function (): void {
        Http::fake([CARTICA.'products/*' => Http::response(['message' => 'No existe'], 404)]);
        $connection = cartica_connect($this);

        (new PublishAvailabilityToCartica($this->merchant->id, (string) Str::ulid(), true, now()->toIso8601ZuluString()))->handle();

        expect($connection->fresh()?->last_error)->toBeNull();
    });

    it('avisa que productos quedan por fuera del plan de Cartica (RF-008-08)', function (): void {
        Queue::fake();
        cartica_connect($this, limit: 2);
        foreach (['Uno', 'Dos', 'Tres', 'Cuatro'] as $i => $name) {
            cartica_product($this, $name, $i);
        }

        expect(CarticaMenu::overLimit($this->merchant->id, 2))->toBe(['Tres', 'Cuatro'])
            ->and(CarticaMenu::overLimit($this->merchant->id, null))->toBe([]);
        cartica_page($this)
            ->assertSee('Tu plan de Cartica muestra 2 productos')
            ->assertSee('Quedan por fuera: Tres, Cuatro.');
    });

    it('la lista de los que quedan por fuera se corta en 20', function (): void {
        Queue::fake();
        cartica_connect($this, limit: 0);
        foreach (range(1, 22) as $i) {
            cartica_product($this, 'P'.$i, $i);
        }

        cartica_page($this)->assertSee('y 2 mas.');
    });
});

describe('Cartica caida (RF-008-06, CA-008-02)', function (): void {
    it('el cambio se guarda, la publicacion reintenta y muestra el error', function (): void {
        Queue::fake();
        Http::fake([CARTICA.'menu' => Http::sequence()
            ->pushFailedConnection()
            ->push(['message' => 'boom'], 503)
            ->push(['applied_version' => 5])]);
        $connection = cartica_connect($this, published: 0);
        cartica_product($this)->update(['price' => 35000]);
        $job = new PublishMenuToCartica($this->merchant->id);

        expect(fn () => $job->handle())->toThrow(CarticaException::class, 'Cartica no responde.')
            ->and(Product::query()->withoutGlobalScopes()->sole()->price)->toBe(35000)
            ->and($connection->fresh()?->last_error)->toBe('Cartica no responde.');
        cartica_page($this)->assertSee('La ultima publicacion fallo')->assertSee('Se reintenta sola.');

        expect(fn () => $job->handle())->toThrow(CarticaException::class, '(503)');

        $job->handle();
        expect($connection->fresh()?->last_error)->toBeNull()
            ->and($connection->fresh()?->published_version)->toBe(MenuVersion::current($this->merchant->id))
            ->and($job->tries)->toBe(10)
            ->and($job->backoff())->toBe([10, 30, 60, 120, 300, 600, 900, 1800, 3600]);
    });

    it('un token revocado no se reintenta', function (): void {
        Queue::fake();
        Http::fake([CARTICA.'menu' => Http::response(['message' => 'Unauthenticated.'], 401)]);
        $connection = cartica_connect($this, published: 0);
        cartica_product($this);
        $job = (new PublishMenuToCartica($this->merchant->id))->withFakeQueueInteractions();

        $job->handle();

        $job->assertFailed();

        expect($connection->fresh()?->last_error)->toContain('rechazo el token')
            ->and($connection->fresh()?->published_version)->toBe(0);
    });

    it('una carta rechazada dice por que', function (): void {
        Http::fake([CARTICA.'menu' => Http::response(['message' => 'El precio debe ser entero.'], 422)]);

        expect(fn () => (new CarticaClient('x'))->publishMenu(['version' => 1, 'categories' => []]))
            ->toThrow(CarticaException::class, 'Cartica rechazo la carta: El precio debe ser entero.');
    });

    it('distingue espera, errores y respuestas raras', function (int $status, mixed $body, string $message): void {
        Http::fake([CARTICA.'merchant' => Http::response($body, $status)]);

        expect(fn () => (new CarticaClient('x'))->merchant())->toThrow(CarticaException::class, $message);
    })->with([
        'espera' => [429, ['message' => 'Too many'], 'pidio esperar'],
        'sin mensaje' => [422, null, 'datos invalidos'],
        'texto' => [200, 'hola', 'no se entiende'],
    ]);

    it('al agotar los intentos deja el error a la vista', function (): void {
        $connection = cartica_connect($this);

        (new PublishMenuToCartica($this->merchant->id))->failed(new RuntimeException('secreto'));
        expect($connection->fresh()?->last_error)->toBe('No se pudo publicar en Cartica.');

        (new PublishMenuToCartica($this->merchant->id))->failed(new CarticaException('Cartica no responde.'));
        expect($connection->fresh()?->last_error)->toBe('Cartica no responde.');
    });

    it('el agotado tambien reintenta y deja el error', function (): void {
        Http::fake([CARTICA.'products/*' => Http::sequence()->push(null, 500)->push(null, 401)]);
        $connection = cartica_connect($this);
        $job = new PublishAvailabilityToCartica($this->merchant->id, 'p1', true, now()->toIso8601ZuluString());

        expect(fn () => $job->handle())->toThrow(CarticaException::class)
            ->and($connection->fresh()?->last_error)->toContain('(500)')
            ->and($job->backoff())->toBe([5, 15, 30, 60, 120]);

        $job = (new PublishAvailabilityToCartica($this->merchant->id, 'p1', true, now()->toIso8601ZuluString()))->withFakeQueueInteractions();
        $job->handle();
        $job->assertFailed();
    });

    it('el token nunca sale en el mensaje de error', function (): void {
        Http::fake([CARTICA.'merchant' => Http::response(['message' => 'x'], 500)]);

        try {
            (new CarticaClient($this->token))->merchant();
        } catch (CarticaException $e) {
            expect($e->getMessage())->not->toContain($this->token);
        }
    });
});

describe('desconectar (HU-008-03)', function (): void {
    it('le pide a Cartica liberar la carta y deja de publicar (RF-008-07)', function (): void {
        cartica_merchant();
        cartica_connect($this);
        cartica_product($this);

        cartica_page($this)
            ->assertSee('Conectado con La Esquina')
            ->callAction('disconnect')
            ->assertNotified('Desconectado de Cartica');

        Http::assertSent(fn (Request $request): bool => $request->method() === 'DELETE' && $request->url() === CARTICA.'link');
        expect(CarticaConnection::query()->withoutGlobalScopes()->count())->toBe(0);

        Queue::fake();
        Product::query()->withoutGlobalScopes()->sole()->update(['price' => 1000]);
        Queue::assertNothingPushed();
    });

    it('desconecta aunque Cartica no conteste', function (): void {
        Http::fake([CARTICA.'link' => Http::response(null, 500)]);
        cartica_connect($this);

        cartica_page($this)->callAction('disconnect');

        expect(CarticaConnection::query()->withoutGlobalScopes()->count())->toBe(0);
    });

    it('si traer la carta falla lo dice', function (): void {
        Http::fake([CARTICA.'menu' => Http::response(null, 500)]);
        cartica_connect($this, published: null);

        cartica_page($this)->callAction('import')->assertNotified('No se pudo traer la carta');

        expect(Product::query()->withoutGlobalScopes()->count())->toBe(0);
    });
});

it('cada comercio ve y publica solo su conexion', function (): void {
    cartica_connect($this);
    $other = Merchant::factory()->create();
    CarticaConnection::query()->create([
        'merchant_id' => $other->id,
        'token' => 'otro',
        'cartica_merchant_id' => '7',
        'cartica_name' => 'Ajena',
        'published_version' => 1,
    ]);

    cartica_page($this)->assertSee('La Esquina')->assertDontSee('Ajena');
    expect(CarticaConnection::query()->count())->toBe(1);

    Queue::fake();
    Product::factory()->for(Category::factory()->for($other))->create(['merchant_id' => $other->id])->update(['price' => 1]);
    Queue::assertPushed(PublishMenuToCartica::class, fn (PublishMenuToCartica $job): bool => $job->merchantId === $other->id);
    Queue::assertNotPushed(PublishMenuToCartica::class, fn (PublishMenuToCartica $job): bool => $job->merchantId === $this->merchant->id);
});
