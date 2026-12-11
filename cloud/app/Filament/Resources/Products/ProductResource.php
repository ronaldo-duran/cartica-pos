<?php

declare(strict_types=1);

namespace App\Filament\Resources\Products;

use App\Actions\Menu\DuplicateProduct;
use App\Filament\Resources\Products\Pages\CreateProduct;
use App\Filament\Resources\Products\Pages\EditProduct;
use App\Filament\Resources\Products\Pages\ListProducts;
use App\Models\Product;
use App\Support\Photos\PhotoStore;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\ToggleColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Livewire\Features\SupportFileUploads\TemporaryUploadedFile;
use UnitEnum;

/**
 * Productos de la carta (RF-002-02 a RF-002-04).
 */
class ProductResource extends Resource
{
    protected static ?string $model = Product::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedSquares2x2;

    protected static string|UnitEnum|null $navigationGroup = 'Carta';

    protected static ?string $modelLabel = 'producto';

    protected static ?string $pluralModelLabel = 'productos';

    protected static ?string $recordTitleAttribute = 'name';

    protected static ?int $navigationSort = 11;

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')->label('Nombre')->required()->maxLength(120),
            TextInput::make('price')
                ->label('Precio')
                ->helperText('En pesos, sin puntos ni decimales.')
                ->prefix('$')
                ->integer()
                ->minValue(0)
                ->maxValue(100_000_000)
                ->required(),
            Select::make('category_id')
                ->label('Categoria')
                ->relationship('category', 'name')
                ->required()
                ->native(false),
            Select::make('station_id')
                ->label('Estacion de la comanda')
                ->helperText('Vacio si no necesita preparacion (una gaseosa).')
                ->relationship('station', 'name')
                ->native(false),
            Textarea::make('description')->label('Descripcion corta')->maxLength(280)->columnSpanFull(),
            FileUpload::make('photo_path')
                ->label('Foto')
                ->helperText('Se muestra en Cartica. La caja no la usa. JPG, PNG o WebP de hasta 5 MB.')
                ->image()
                ->disk(PhotoStore::DISK)
                ->visibility('public')
                ->acceptedFileTypes(['image/jpeg', 'image/png', 'image/webp'])
                ->maxSize(5120)
                ->saveUploadedFileUsing(fn (TemporaryUploadedFile $file): string => PhotoStore::store($file, 'photos', 'photo_path'))
                ->columnSpanFull(),
            Select::make('modifierGroups')
                ->label('Adicionales')
                ->relationship('modifierGroups', 'name')
                ->multiple()
                ->preload()
                ->columnSpanFull(),
            self::recipe()
                ->helperText('Cuanto gasta una unidad vendida. Vacio: este producto no toca el inventario. Si se vende tal cual (una gaseosa), crea el insumo y pon 1.'),
            Toggle::make('is_active')->label('Activo')->default(true),
            Toggle::make('is_sold_out')->label('Agotado'),
        ])->columns(2);
    }

    /**
     * Receta para el inventario (RF-016-02). La usan productos y opciones de
     * adicionales.
     */
    public static function recipe(): Repeater
    {
        return Repeater::make('recipeLines')
            ->label('Receta para el inventario')
            ->relationship()
            ->schema([
                Select::make('supply_id')
                    ->label('Insumo')
                    ->relationship('supply', 'name')
                    ->required()
                    ->distinct()
                    ->native(false),
                TextInput::make('quantity')
                    ->label('Cantidad')
                    ->helperText('En la unidad del insumo.')
                    ->integer()
                    ->minValue(1)
                    ->maxValue(1_000_000)
                    ->default(1)
                    ->required(),
            ])
            ->columns(2)
            ->defaultItems(0)
            ->addActionLabel('Agregar insumo')
            ->columnSpanFull();
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('Nombre')->searchable(),
                TextColumn::make('category.name')->label('Categoria'),
                TextColumn::make('price')->label('Precio')->formatStateUsing(fn (int $state): string => '$ '.number_format($state, 0, ',', '.')),
                TextColumn::make('station.name')->label('Estacion')->placeholder('—'),
                ToggleColumn::make('is_sold_out')->label('Agotado'),
                ToggleColumn::make('is_active')->label('Activo'),
            ])
            ->filters([
                SelectFilter::make('category_id')->label('Categoria')->relationship('category', 'name'),
            ])
            ->reorderable('position')
            ->defaultSort('position')
            ->recordActions([
                Action::make('duplicate')
                    ->label('Duplicar')
                    ->icon(Heroicon::OutlinedDocumentDuplicate)
                    ->action(function (Product $record): void {
                        app(DuplicateProduct::class)->handle($record);
                        Notification::make()->title('Producto duplicado e inactivo; revisalo y activalo.')->success()->send();
                    }),
                EditAction::make(),
                DeleteAction::make(),
            ])
            ->emptyStateHeading('Todavia no hay productos');
    }

    public static function getPages(): array
    {
        return [
            'index' => ListProducts::route('/'),
            'create' => CreateProduct::route('/create'),
            'edit' => EditProduct::route('/{record}/edit'),
        ];
    }
}
