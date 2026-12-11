<?php

declare(strict_types=1);

namespace App\Filament\Resources\Merchants;

use App\Filament\Resources\Merchants\Pages\EditMerchant;
use App\Models\Merchant;
use App\Support\Photos\PhotoStore;
use App\Support\Tenancy\Tenant;
use BackedEnum;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Livewire\Features\SupportFileUploads\TemporaryUploadedFile;

/**
 * Datos del comercio (RF-001-04). Una sola pagina: editar el propio.
 *
 * El logo se sube junto con las fotos de producto (spec 002), con la misma
 * recodificacion.
 */
class MerchantResource extends Resource
{
    protected static ?string $model = Merchant::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedBuildingStorefront;

    protected static ?string $modelLabel = 'comercio';

    protected static ?string $navigationLabel = 'Mi comercio';

    protected static ?int $navigationSort = 1;

    /**
     * @return Builder<Merchant>
     */
    public static function getEloquentQuery(): Builder
    {
        return Merchant::query()->whereKey(app(Tenant::class)->merchantId());
    }

    public static function getNavigationUrl(): string
    {
        return static::getUrl('edit', ['record' => app(Tenant::class)->merchantId()]);
    }

    /**
     * No hay listado: el unico comercio es el propio.
     *
     * @param  array<mixed>  $parameters
     */
    public static function getIndexUrl(array $parameters = [], bool $isAbsolute = true, ?string $panel = null, ?Model $tenant = null, bool $shouldGuessMissingParameters = false): string
    {
        return static::getUrl('edit', ['record' => app(Tenant::class)->merchantId()], $isAbsolute, $panel, $tenant);
    }

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')->label('Nombre')->required()->maxLength(120),
            TextInput::make('tax_id')->label('NIT o cedula')->maxLength(20)->regex('/^[0-9-]+$/'),
            TextInput::make('address')->label('Direccion')->maxLength(160),
            TextInput::make('phone')->label('Telefono')->tel()->maxLength(20),
            Select::make('timezone')
                ->label('Zona horaria')
                ->options(['America/Bogota' => 'Colombia (America/Bogota)'])
                ->required()
                ->native(false),
            FileUpload::make('logo_path')
                ->label('Logo')
                ->helperText('Viaja a Cartica con la carta si estas conectado. JPG, PNG o WebP de hasta 5 MB.')
                ->image()
                ->disk(PhotoStore::DISK)
                ->visibility('public')
                ->acceptedFileTypes(['image/jpeg', 'image/png', 'image/webp'])
                ->maxSize(5120)
                ->saveUploadedFileUsing(fn (TemporaryUploadedFile $file): string => PhotoStore::store($file, 'logos', 'logo_path')),
        ]);
    }

    public static function getPages(): array
    {
        return [
            'edit' => EditMerchant::route('/{record}/edit'),
        ];
    }
}
