<?php

declare(strict_types=1);

namespace App\Notifications;

use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/**
 * Correo al equipo con un error de la nube, sin datos personales
 * (RF-010-05). Se manda en el momento: si la cola es lo que fallo, el aviso
 * igual sale.
 */
final class ErrorAlert extends Notification
{
    public function __construct(
        public readonly string $exception,
        public readonly string $where,
        public readonly string $context,
        public readonly string $at,
    ) {}

    /**
     * @return list<string>
     */
    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Error en la nube de Cartica POS: '.class_basename($this->exception))
            ->line('Error: '.$this->exception)
            ->line('Donde: '.$this->where)
            ->line('Peticion: '.$this->context)
            ->line('Hora (UTC): '.$this->at)
            ->line('El detalle esta en el log del servidor. Este error no vuelve a avisar en 10 minutos.');
    }
}
