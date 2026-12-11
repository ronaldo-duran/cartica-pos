<?php

declare(strict_types=1);

namespace App\Support\Cartica;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;

/**
 * Habla con la API de integracion de Cartica (docs/contracts/cartica-v1.md).
 * Solo la nube del POS la usa; la caja nunca (ADR 0004).
 */
final readonly class CarticaClient
{
    public function __construct(private string $token) {}

    /**
     * @return array{id: string, name: string, menu_url: string|null, product_limit: int|null}
     */
    public function merchant(): array
    {
        $json = $this->json($this->send('get', 'merchant'));

        return [
            'id' => is_scalar($json['id'] ?? null) ? (string) $json['id'] : '',
            'name' => is_string($json['name'] ?? null) ? $json['name'] : '',
            'menu_url' => is_string($json['menu_url'] ?? null) ? $json['menu_url'] : null,
            'product_limit' => is_int($json['product_limit'] ?? null) ? $json['product_limit'] : null,
        ];
    }

    /**
     * Carta de Cartica para importarla al POS (RF-008-02).
     *
     * @return array<string, mixed>
     */
    public function menu(): array
    {
        return $this->json($this->send('get', 'menu'));
    }

    /**
     * Publica la carta completa. Devuelve la version que Cartica tiene
     * aplicada: si es mayor que la enviada, la enviada era vieja.
     *
     * @param  array<string, mixed>  $menu
     */
    public function publishMenu(array $menu): int
    {
        $json = $this->json($this->send('put', 'menu', $menu));

        return is_int($json['applied_version'] ?? null) ? $json['applied_version'] : 0;
    }

    public function publishAvailability(string $externalId, bool $soldOut, string $changedAt): void
    {
        $response = $this->send('put', 'products/'.rawurlencode($externalId).'/availability', [
            'is_sold_out' => $soldOut,
            'changed_at' => $changedAt,
        ], allowNotFound: true);

        // 404: Cartica aun no conoce el producto; la carta completa lo trae.
        unset($response);
    }

    public function release(): void
    {
        $this->send('delete', 'link', allowNotFound: true);
    }

    /**
     * @param  array<string, mixed>  $body
     */
    private function send(string $method, string $path, array $body = [], bool $allowNotFound = false): Response
    {
        $base = rtrim(config()->string('services.cartica.url'), '/');
        if ($base === '') {
            throw new CarticaException('Falta configurar la direccion de Cartica en el servidor.', retry: false);
        }

        try {
            $response = $this->request()->send(strtoupper($method), $base.'/api/pos/v1/'.$path, $body === [] ? [] : ['json' => $body]);
        } catch (ConnectionException) {
            throw new CarticaException('Cartica no responde.');
        }

        if ($response->successful() || ($allowNotFound && $response->status() === 404)) {
            return $response;
        }

        throw match (true) {
            $response->status() === 401 => new CarticaException('Cartica rechazo el token. Genera uno nuevo en el panel de Cartica.', retry: false),
            $response->status() === 422 => new CarticaException('Cartica rechazo la carta: '.$this->firstError($response), retry: false),
            $response->status() === 429 => new CarticaException('Cartica pidio esperar un momento.'),
            default => new CarticaException('Cartica respondio con un error ('.$response->status().').'),
        };
    }

    private function request(): PendingRequest
    {
        return Http::withToken($this->token)
            ->acceptJson()
            ->timeout(config()->integer('services.cartica.timeout'))
            ->withUserAgent('CarticaPOS');
    }

    /**
     * @return array<string, mixed>
     */
    private function json(Response $response): array
    {
        $json = $response->json();

        if (! is_array($json)) {
            throw new CarticaException('Cartica respondio algo que no se entiende.');
        }

        /** @var array<string, mixed> $json */
        return $json;
    }

    private function firstError(Response $response): string
    {
        $message = $response->json('message');

        return is_string($message) ? mb_substr($message, 0, 150) : 'datos invalidos';
    }
}
