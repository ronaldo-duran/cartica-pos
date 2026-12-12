<?php

declare(strict_types=1);

namespace App\Support\Inventory;

use App\Models\StockMovement;
use App\Support\Tenancy\Tenant;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Carbon;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Movimientos de inventario en CSV (RF-016-07), con el mismo formato que
 * los reportes: coma, UTF-8 con BOM y sin formulas.
 */
final class StockCsv
{
    /**
     * @param  Builder<StockMovement>  $query
     */
    public static function download(Builder $query): StreamedResponse
    {
        $timezone = app(Tenant::class)->timezone();
        $file = 'inventario-'.Carbon::now($timezone)->format('Y-m-d').'.csv';

        return response()->streamDownload(function () use ($query, $timezone): void {
            $out = fopen('php://output', 'w');
            if ($out === false) {
                return;
            }
            fwrite($out, "\u{FEFF}");
            fputcsv($out, ['Fecha', 'Insumo', 'Tipo', 'Cantidad', 'Unidad', 'Pedido', 'Proveedor', 'Nota', 'Quien'], escape: '');
            foreach ($query->with(['supply', 'order', 'user'])->lazy() as $m) {
                fputcsv($out, array_map(self::safe(...), [
                    $m->occurred_at->setTimezone($timezone)->format('Y-m-d H:i'),
                    $m->supply->name,
                    $m->kind->label(),
                    $m->quantity,
                    $m->supply->unit->short(),
                    $m->order->number ?? '',
                    $m->supplier ?? '',
                    $m->note ?? '',
                    $m->user->name ?? 'Caja',
                ]), escape: '');
            }
            fclose($out);
        }, $file, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    private static function safe(string|int $value): string|int
    {
        return is_string($value) && preg_match('/^[=+\-@\t\r]/', $value) === 1 ? "'".$value : $value;
    }
}
