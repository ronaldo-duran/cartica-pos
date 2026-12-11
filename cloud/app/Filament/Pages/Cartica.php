<?php

declare(strict_types=1);

namespace App\Filament\Pages;

use App\Jobs\PublishMenuToCartica;
use App\Models\CarticaConnection;
use App\Models\Product;
use App\Support\Cartica\CarticaClient;
use App\Support\Cartica\CarticaException;
use App\Support\Cartica\CarticaImport;
use App\Support\Cartica\CarticaMenu;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\TextInput;
use Filament\Infolists\Components\TextEntry;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\Callout;
use Filament\Schemas\Components\EmbeddedSchema;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use SensitiveParameter;

/**
 * Conectar el comercio con Cartica y ver como va la publicacion (spec 008).
 */
class Cartica extends Page
{
    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedGlobeAlt;

    protected static ?string $navigationLabel = 'Cartica';

    protected static ?string $title = 'Carta en Cartica';

    protected static ?int $navigationSort = 20;

    /**
     * @var array<string, mixed>
     */
    public array $data = [];

    public function form(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextInput::make('token')
                    ->label('Token de Cartica')
                    ->helperText('Generalo en el panel de Cartica, en Integraciones. Se guarda cifrado.')
                    ->password()
                    ->required()
                    ->maxLength(200),
            ])
            ->statePath('data');
    }

    public function content(Schema $schema): Schema
    {
        $connection = $this->connection();

        if ($connection === null) {
            return $schema->components([
                Section::make('Conectar con Cartica')
                    ->description('Tu carta se edita aqui, en el POS, y se publica sola en Cartica: productos, precios, adicionales y agotados. Perfil, horario y fotos siguen en Cartica.')
                    ->schema([
                        EmbeddedSchema::make('form'),
                        Actions::make([
                            Action::make('connect')->label('Conectar')->action(fn () => $this->connect()),
                        ]),
                    ]),
            ]);
        }

        $merchantId = $connection->merchant_id;
        $hasMenu = Product::query()->exists();
        $left = CarticaMenu::overLimit($merchantId, $connection->product_limit);
        $zone = app(Tenant::class)->timezone();

        return $schema->components([
            ...($connection->last_error === null ? [] : [
                Callout::make('La ultima publicacion fallo')
                    ->description($connection->last_error.' Se reintenta sola.')
                    ->danger(),
            ]),
            ...($left === [] ? [] : [
                Callout::make('Tu plan de Cartica muestra '.$connection->product_limit.' productos')
                    ->description('Quedan por fuera: '.implode(', ', array_slice($left, 0, 20)).(count($left) > 20 ? ' y '.(count($left) - 20).' mas.' : '.'))
                    ->warning(),
            ]),
            ...($connection->published_version !== null ? [] : [
                Callout::make('Falta la primera publicacion')
                    ->description($hasMenu
                        ? 'Publicar reemplaza la carta que tienes en Cartica por la del POS. Desde ese momento la carta se edita aqui.'
                        : 'El POS aun no tiene carta. Puedes traer la de Cartica y seguir editandola aqui.')
                    ->info(),
            ]),
            Section::make('Conectado con '.$connection->cartica_name)->columns(['default' => 1, 'md' => 3])->schema([
                TextEntry::make('menu_url')->label('Carta publica')->state($connection->menu_url ?? '—')->url($connection->menu_url, true),
                TextEntry::make('published')->label('Ultima publicacion')
                    ->state($connection->published_at?->setTimezone($zone)->format('d/m/Y H:i') ?? 'Todavia no'),
                TextEntry::make('version')->label('Version publicada')->state((string) ($connection->published_version ?? '—')),
                TextEntry::make('error_at')->label('Ultimo error')
                    ->state($connection->last_error_at?->setTimezone($zone)->format('d/m/Y H:i') ?? 'Ninguno'),
            ]),
        ]);
    }

    /**
     * @return array<Action>
     */
    protected function getHeaderActions(): array
    {
        $connection = $this->connection();
        if ($connection === null) {
            return [];
        }

        $hasMenu = Product::query()->exists();
        $first = $connection->published_version === null;

        return [
            Action::make('import')
                ->label('Traer la carta de Cartica')
                ->visible(! $hasMenu)
                ->requiresConfirmation()
                ->action(fn () => $this->import($connection)),
            Action::make('publish')
                ->label($first ? 'Publicar mi carta en Cartica' : 'Publicar ahora')
                ->visible($hasMenu)
                ->requiresConfirmation($first)
                ->modalDescription('La carta de Cartica se reemplaza por la del POS.')
                ->action(fn () => $this->publish($connection)),
            Action::make('disconnect')
                ->label('Desconectar')
                ->color('danger')
                ->requiresConfirmation()
                ->modalDescription('El POS deja de publicar y la carta vuelve a ser editable en Cartica.')
                ->action(fn () => $this->disconnect($connection)),
        ];
    }

    public function connect(): void
    {
        /** @var array{token?: string} $data */
        $data = $this->getSchema('form')?->getState() ?? [];
        $this->verifyAndSave($data['token'] ?? '');
    }

    private function verifyAndSave(#[SensitiveParameter] string $token): void
    {
        try {
            $merchant = (new CarticaClient(trim($token)))->merchant();
        } catch (CarticaException $e) {
            Notification::make()->title('No se pudo conectar')->body($e->getMessage())->danger()->send();

            return;
        }

        CarticaConnection::query()->create([
            'token' => trim($token),
            'cartica_merchant_id' => $merchant['id'],
            'cartica_name' => $merchant['name'] !== '' ? mb_substr($merchant['name'], 0, 120) : 'tu comercio',
            'menu_url' => $merchant['menu_url'],
            'product_limit' => $merchant['product_limit'],
        ]);
        $this->data = [];

        Notification::make()->title('Conectado con '.$merchant['name'])->success()->send();
    }

    private function import(CarticaConnection $connection): void
    {
        try {
            $counts = CarticaImport::run($connection->merchant_id, (new CarticaClient($connection->token))->menu());
        } catch (CarticaException $e) {
            Notification::make()->title('No se pudo traer la carta')->body($e->getMessage())->danger()->send();

            return;
        }

        $this->publish($connection);
        Notification::make()
            ->title(sprintf('Carta traida: %d categorias, %d productos', $counts['categories'], $counts['products']))
            ->success()
            ->send();
    }

    private function publish(CarticaConnection $connection): void
    {
        // En cola, nunca dentro de la peticion (RNF-008-02).
        if ($connection->published_version === null) {
            $connection->forceFill(['published_version' => 0])->save();
        }
        PublishMenuToCartica::dispatch($connection->merchant_id, force: true);

        Notification::make()->title('Publicando en Cartica')->body('En menos de un minuto se ve alla.')->success()->send();
    }

    private function disconnect(CarticaConnection $connection): void
    {
        $released = true;
        try {
            (new CarticaClient($connection->token))->release();
        } catch (CarticaException) {
            $released = false;
        }
        $connection->delete();

        Notification::make()
            ->title('Desconectado de Cartica')
            ->body($released ? 'La carta ya se puede editar en Cartica.' : 'No pudimos avisarle a Cartica: libera la carta desde su panel.')
            ->success()
            ->send();
    }

    private function connection(): ?CarticaConnection
    {
        return CarticaConnection::query()->first();
    }
}
