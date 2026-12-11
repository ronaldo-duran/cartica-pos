<?php

declare(strict_types=1);

namespace App\Support\Reports;

use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Descargas en CSV del reporte (RF-007-08). Separador coma, UTF-8 con BOM
 * para que Excel muestre bien las tildes.
 */
final class ReportCsv
{
    public static function orders(SalesReport $report): StreamedResponse
    {
        return self::download('pedidos', $report, ['Fecha', 'Numero', 'Caja', 'Tipo', 'Total', 'Efectivo', 'Transferencia', 'Datafono'], array_map(
            fn (array $r): array => [$r['date'], $r['number'], $r['register'], $r['kind'], $r['total'], $r['cash'], $r['transfer'], $r['card']],
            $report->orders,
        ));
    }

    public static function products(SalesReport $report): StreamedResponse
    {
        $rows = [];
        foreach ($report->products as $r) {
            $rows[] = ['Producto', $r['name'], $r['units'], $r['value']];
        }
        foreach ($report->modifiers as $r) {
            $rows[] = ['Adicional', $r['name'], $r['units'], $r['value']];
        }

        return self::download('productos', $report, ['Tipo', 'Nombre', 'Unidades', 'Valor'], $rows);
    }

    public static function control(SalesReport $report): StreamedResponse
    {
        $rows = [];
        foreach ($report->control as $r) {
            $rows[] = [$r['at'], $r['register'], $r['staff'], $r['kind'], $r['detail'], $r['reason'], '', '', ''];
        }
        foreach ($report->closings as $r) {
            $rows[] = [$r['closed_at'], $r['register'], $r['closer'], 'Cierre de caja', '', '', $r['expected'], $r['counted'], $r['difference']];
        }

        return self::download('control', $report, ['Fecha', 'Caja', 'Quien', 'Que', 'Detalle', 'Motivo', 'Esperado', 'Contado', 'Diferencia'], $rows);
    }

    /**
     * @param  list<string>  $header
     * @param  list<list<string|int>>  $rows
     */
    private static function download(string $name, SalesReport $report, array $header, array $rows): StreamedResponse
    {
        $file = sprintf('%s-%s-%s.csv', $name, $report->range->from, $report->range->to);

        return response()->streamDownload(function () use ($header, $rows): void {
            $out = fopen('php://output', 'w');
            if ($out === false) {
                return;
            }
            fwrite($out, "\u{FEFF}");
            fputcsv($out, $header, escape: '');
            foreach ($rows as $row) {
                fputcsv($out, array_map(self::safe(...), $row), escape: '');
            }
            fclose($out);
        }, $file, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    /**
     * Evita que Excel ejecute una formula escrita en un motivo o un nombre.
     */
    private static function safe(string|int $value): string|int
    {
        return is_string($value) && preg_match('/^[=+\-@\t\r]/', $value) === 1 ? "'".$value : $value;
    }
}
