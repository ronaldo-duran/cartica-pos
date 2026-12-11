<?php

declare(strict_types=1);

namespace App\Support\Reports;

use Carbon\CarbonImmutable;
use DateTimeInterface;
use InvalidArgumentException;

/**
 * Rango de dias del reporte en la zona del comercio (RNF-007-03). La base
 * guarda UTC; aqui se convierten los bordes del dia local.
 */
final readonly class ReportRange
{
    public CarbonImmutable $start;

    public CarbonImmutable $end;

    public function __construct(
        public string $from,
        public string $to,
        public string $timezone,
        public ?string $registerId = null,
    ) {
        $start = CarbonImmutable::createFromFormat('!Y-m-d', $from, $timezone);
        $end = CarbonImmutable::createFromFormat('!Y-m-d', $to, $timezone);

        if (! $start instanceof CarbonImmutable || ! $end instanceof CarbonImmutable || $end->lt($start)) {
            throw new InvalidArgumentException('Rango de fechas invalido.');
        }

        $this->start = $start->utc();
        $this->end = $end->addDay()->utc();
    }

    public static function today(string $timezone, ?string $registerId = null): self
    {
        $today = CarbonImmutable::now($timezone)->toDateString();

        return new self($today, $today, $timezone, $registerId);
    }

    /**
     * Dias que abarca, para el ticket promedio por dia y el CSV.
     */
    public function days(): int
    {
        return (int) $this->start->diffInDays($this->end);
    }

    public function local(DateTimeInterface $moment): CarbonImmutable
    {
        return CarbonImmutable::instance($moment)->setTimezone($this->timezone);
    }

    public function label(): string
    {
        return $this->from === $this->to ? $this->from : $this->from.' a '.$this->to;
    }
}
