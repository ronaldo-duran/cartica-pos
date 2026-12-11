<?php

declare(strict_types=1);

namespace App\Filament\Pages\Auth;

use App\Actions\Merchants\CreateMerchantAccount;
use App\Support\Legal\LegalDocuments;
use Filament\Auth\Pages\Register as BaseRegister;
use Filament\Forms\Components\Checkbox;
use Filament\Forms\Components\TextInput;
use Filament\Schemas\Components\Component;
use Filament\Schemas\Schema;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\HtmlString;
use SensitiveParameter;

/**
 * Registro del comercio (HU-001-01, RF-001-01).
 *
 * Al formulario de Filament se le suman el nombre del comercio, el telefono y
 * la aceptacion expresa de terminos y politica de datos. Filament ya limita
 * los intentos y manda la verificacion de correo (RF-001-02).
 */
class Register extends BaseRegister
{
    public function getHeading(): string
    {
        return 'Crea la cuenta de tu comercio';
    }

    public function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('merchant_name')
                ->label('Nombre del comercio')
                ->required()
                ->maxLength(120)
                ->autofocus(),
            $this->getNameFormComponent(),
            $this->getEmailFormComponent(),
            TextInput::make('phone')
                ->label('Celular')
                ->tel()
                ->required()
                ->regex('/^3\d{9}$/')
                ->validationMessages(['regex' => 'Escribe un celular colombiano de 10 digitos que empiece por 3.']),
            $this->getPasswordFormComponent(),
            $this->getPasswordConfirmationFormComponent(),
            Checkbox::make('accept_legal')
                ->label(new HtmlString(
                    'Acepto los <a href="'.e(route('legal.show', LegalDocuments::TERMS)).'" target="_blank" class="underline">terminos y condiciones</a> '
                    .'y autorizo el tratamiento de mis datos segun la <a href="'.e(route('legal.show', LegalDocuments::PRIVACY)).'" target="_blank" class="underline">politica de datos</a>.',
                ))
                ->accepted()
                ->validationMessages(['accepted' => 'Debes aceptar los terminos y la politica de datos para crear la cuenta.']),
        ]);
    }

    protected function getNameFormComponent(): Component
    {
        return TextInput::make('name')
            ->label('Tu nombre')
            ->required()
            ->maxLength(120);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    protected function handleRegistration(#[SensitiveParameter] array $data): Model
    {
        return app(CreateMerchantAccount::class)->handle(
            merchantName: self::text($data, 'merchant_name'),
            ownerName: self::text($data, 'name'),
            email: self::text($data, 'email'),
            phone: self::text($data, 'phone'),
            password: self::text($data, 'password'),
            ipAddress: request()->ip(),
        );
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private static function text(array $data, string $key): string
    {
        $value = $data[$key] ?? '';

        return is_string($value) ? $value : '';
    }
}
