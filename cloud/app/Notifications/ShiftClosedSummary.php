<?php

declare(strict_types=1);

namespace App\Notifications;

use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Filament\Resources\Shifts\ShiftResource;
use App\Models\Order;
use App\Models\Shift;
use App\Support\Shifts\ShiftLedger;
use App\Support\Tenancy\Tenant;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/**
 * Resumen corto al cerrar un turno (RF-007-07). Lleva los numeros ya
 * calculados: la cola no necesita volver a consultar el turno.
 */
final class ShiftClosedSummary extends Notification implements ShouldQueue
{
    use Queueable;

    /**
     * @param  array<string, array{expected: int, counted: int, difference: int}>  $methods
     */
    private function __construct(
        public readonly string $shiftId,
        public readonly string $register,
        public readonly string $closedAt,
        public readonly string $closer,
        public readonly int $sales,
        public readonly int $orders,
        public readonly array $methods,
    ) {
        $this->afterCommit();
    }

    public static function for(Shift $shift): self
    {
        $ledger = ShiftLedger::for($shift);
        $methods = [];
        foreach (PaymentMethod::cases() as $method) {
            $expected = $ledger->expected($method);
            $counted = $ledger->counted($shift, $method) ?? 0;
            $methods[$method->value] = ['expected' => $expected, 'counted' => $counted, 'difference' => $counted - $expected];
        }

        $closedAt = $shift->closed_at ?? now();

        return new self(
            $shift->id,
            $shift->register->name,
            $closedAt->setTimezone(app(Tenant::class)->timezone())->format('d/m/Y H:i'),
            $shift->closer->name ?? '—',
            $ledger->totalSales(),
            Order::query()->where('shift_id', $shift->id)->where('status', OrderStatus::Paid->value)->count(),
            $methods,
        );
    }

    /**
     * @return list<string>
     */
    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $money = ShiftResource::money(...);
        $mail = (new MailMessage)
            ->subject(sprintf('Cierre de %s: %s', $this->register, $money($this->sales)))
            ->greeting('Cierre de '.$this->register)
            ->line(sprintf('%s cerro el turno el %s.', $this->closer, $this->closedAt))
            ->line(sprintf('Ventas: %s en %d %s.', $money($this->sales), $this->orders, $this->orders === 1 ? 'pedido' : 'pedidos'));

        foreach (PaymentMethod::cases() as $method) {
            $row = $this->methods[$method->value];
            $line = sprintf('%s: esperado %s, contado %s', $method->label(), $money($row['expected']), $money($row['counted']));
            $mail->line($row['difference'] === 0 ? $line.', cuadra.' : $line.', diferencia '.$money($row['difference']).'.');
        }

        return $mail
            ->action('Ver el turno', ShiftResource::getUrl('view', ['record' => $this->shiftId], panel: 'panel'))
            ->salutation('Cartica POS');
    }
}
