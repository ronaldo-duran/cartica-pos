import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/ulid.dart';
import '../../data/db/database.dart';
import '../../money/cop.dart';
import '../../money/payment_method.dart';
import '../events/event_recorder.dart';
import '../session/local_store.dart';

const eventShiftOpened = 'shift.opened';
const eventCashMoved = 'cash.moved';
const eventShiftClosed = 'shift.closed';

/// Quienes manejan plata en la caja: dueno y cajero (spec 006).
bool canHandleCash(String role) => role == 'owner' || role == 'cashier';

/// Quien puede tomar pedidos: la caja y el mesero (RF-012-01).
bool canTakeOrders(String role) => canHandleCash(role) || role == 'waiter';

enum CashDirection { cashIn, cashOut }

extension CashDirectionWire on CashDirection {
  String get wire => this == CashDirection.cashIn ? 'in' : 'out';
}

/// El turno abierto.
class OpenShift {
  const OpenShift({
    required this.id,
    required this.openedBy,
    required this.openedAt,
    required this.openingCash,
  });

  final String id;
  final String openedBy;
  final DateTime openedAt;
  final int openingCash;
}

/// De donde salen las ventas del turno. La spec 003 lo conecta a los
/// pedidos y pagos; mientras tanto no hay ventas.
abstract interface class SalesLedger {
  /// Total cobrado por medio de pago, ya sin vueltas ni anulados.
  Future<Map<PaymentMethod, int>> salesByMethod(String shiftId);

  /// Pedidos abiertos (mesas sin cobrar) del turno (RF-006-08).
  Future<int> openOrders(String shiftId);

  /// Al abrir un turno: adopta los pedidos que se pasaron del anterior.
  Future<void> onShiftOpened(String shiftId);
}

class NoSales implements SalesLedger {
  const NoSales();

  @override
  Future<Map<PaymentMethod, int>> salesByMethod(String shiftId) async => {};

  @override
  Future<int> openOrders(String shiftId) async => 0;

  @override
  Future<void> onShiftOpened(String shiftId) async {}
}

/// Cuadre del turno calculado desde los hechos, nunca desde un total
/// guardado aparte (RNF-006-01).
class ShiftSummary {
  const ShiftSummary({
    required this.openingCash,
    required this.cashIn,
    required this.cashOut,
    required this.sales,
  });

  final int openingCash;
  final int cashIn;
  final int cashOut;
  final Map<PaymentMethod, int> sales;

  /// Base + ventas en efectivo + entradas - salidas (RF-006-07); los demas
  /// medios, lo vendido.
  int expected(PaymentMethod method) => method == PaymentMethod.cash
      ? openingCash + (sales[PaymentMethod.cash] ?? 0) + cashIn - cashOut
      : sales[method] ?? 0;

  int get totalSales => sales.values.fold(0, (a, b) => a + b);
}

/// Resultado de cerrar: esperado, contado y diferencia por medio.
class ShiftClosing {
  const ShiftClosing({required this.summary, required this.counted});

  final ShiftSummary summary;
  final Map<PaymentMethod, int> counted;

  int difference(PaymentMethod method) =>
      (counted[method] ?? 0) - summary.expected(method);

  /// Resumen corto para mandarlo por WhatsApp al dueno (PA-007-01).
  String asText(String register, DateTime closedAt) {
    String two(int n) => n.toString().padLeft(2, '0');
    final buffer = StringBuffer()
      ..writeln(
        'Cierre de $register ${two(closedAt.day)}/${two(closedAt.month)} '
        '${two(closedAt.hour)}:${two(closedAt.minute)}',
      )
      ..writeln('Ventas: ${formatCop(summary.totalSales)}');
    for (final m in PaymentMethod.values) {
      final diff = difference(m);
      buffer.writeln(
        '${m.label}: esperado ${formatCop(summary.expected(m))}, '
        'contado ${formatCop(counted[m] ?? 0)}'
        '${diff == 0 ? ', cuadra' : ', diferencia ${formatCop(diff)}'}',
      );
    }
    return buffer.toString().trimRight();
  }
}

class ShiftException implements Exception {
  const ShiftException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Turnos y movimientos de efectivo de la caja, sin internet
/// (RNF-006-02). Cada cambio guarda su evento en la misma transaccion.
class ShiftRepository {
  ShiftRepository(
    this._db,
    this._events, {
    this.sales = const NoSales(),
    UlidGenerator? ulids,
  }) : _ulids = ulids ?? UlidGenerator();

  final AppDatabase _db;
  final EventRecorder _events;
  final SalesLedger sales;
  final UlidGenerator _ulids;

  Future<OpenShift?> current() async {
    final row =
        await (_db.select(_db.shifts)
              ..where((s) => s.closedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    return row == null
        ? null
        : OpenShift(
            id: row.id,
            openedBy: row.openedBy,
            openedAt: row.openedAt,
            openingCash: row.openingCash,
          );
  }

  /// Abre el turno con la base en efectivo (RF-006-01, RF-006-02).
  Future<OpenShift> open({
    required Staff staff,
    required int openingCash,
  }) async {
    _requireCashRole(staff);
    if (openingCash < 0) {
      throw const ShiftException('La base no puede ser negativa.');
    }
    return _db.transaction(() async {
      if (await current() != null) {
        throw const ShiftException('Ya hay un turno abierto en esta caja.');
      }
      final id = _ulids.next();
      final now = _events.clock();
      await _db
          .into(_db.shifts)
          .insert(
            ShiftsCompanion.insert(
              id: id,
              openedBy: staff.id,
              openedAt: now,
              openingCash: openingCash,
            ),
          );
      await _events.record(
        type: eventShiftOpened,
        staffId: staff.id,
        payload: {'shift_id': id, 'opening_cash': openingCash},
      );
      await sales.onShiftOpened(id);
      return OpenShift(
        id: id,
        openedBy: staff.id,
        openedAt: now,
        openingCash: openingCash,
      );
    });
  }

  /// Entrada o salida de efectivo con motivo (RF-006-03).
  Future<void> moveCash({
    required Staff staff,
    required CashDirection direction,
    required int amount,
    required String reason,
  }) async {
    _requireCashRole(staff);
    if (amount <= 0) {
      throw const ShiftException('El valor debe ser mayor que cero.');
    }
    if (reason.trim().isEmpty) {
      throw const ShiftException('Escribe el motivo.');
    }
    return _db.transaction(() async {
      final shift = await _requireOpen();
      final id = _ulids.next();
      await _db
          .into(_db.cashMovements)
          .insert(
            CashMovementsCompanion.insert(
              id: id,
              shiftId: shift.id,
              direction: direction.wire,
              amount: amount,
              reason: reason.trim(),
              staffId: staff.id,
              createdAt: _events.clock(),
            ),
          );
      await _events.record(
        type: eventCashMoved,
        staffId: staff.id,
        payload: {
          'shift_id': shift.id,
          'movement_id': id,
          'direction': direction.wire,
          'amount': amount,
          'reason': reason.trim(),
        },
      );
    });
  }

  Future<ShiftSummary> summary(String shiftId) async {
    final shift = await (_db.select(
      _db.shifts,
    )..where((s) => s.id.equals(shiftId))).getSingle();
    final movements = await (_db.select(
      _db.cashMovements,
    )..where((m) => m.shiftId.equals(shiftId))).get();
    var cashIn = 0;
    var cashOut = 0;
    for (final m in movements) {
      if (m.direction == CashDirection.cashIn.wire) {
        cashIn += m.amount;
      } else {
        cashOut += m.amount;
      }
    }
    return ShiftSummary(
      openingCash: shift.openingCash,
      cashIn: cashIn,
      cashOut: cashOut,
      sales: await sales.salesByMethod(shiftId),
    );
  }

  /// Cierra con lo contado (RF-006-06 a RF-006-09). Un turno cerrado no se
  /// reabre.
  Future<ShiftClosing> close({
    required Staff staff,
    required Map<PaymentMethod, int> counted,
  }) async {
    _requireCashRole(staff);
    if (counted.values.any((v) => v < 0)) {
      throw const ShiftException('Lo contado no puede ser negativo.');
    }
    return _db.transaction(() async {
      final shift = await _requireOpen();
      final open = await sales.openOrders(shift.id);
      if (open > 0) {
        throw ShiftException(
          'Hay $open ${open == 1 ? 'pedido abierto' : 'pedidos abiertos'}. '
          'Cobralos o pasalos al siguiente turno antes de cerrar.',
        );
      }
      final summary = await this.summary(shift.id);
      final full = {
        for (final method in PaymentMethod.values) method: counted[method] ?? 0,
      };
      final closing = ShiftClosing(summary: summary, counted: full);
      final countedJson = {for (final e in full.entries) e.key.name: e.value};
      await (_db.update(_db.shifts)..where((s) => s.id.equals(shift.id))).write(
        ShiftsCompanion(
          closedAt: Value(_events.clock()),
          closedBy: Value(staff.id),
          counted: Value(jsonEncode(countedJson)),
        ),
      );
      await _events.record(
        type: eventShiftClosed,
        staffId: staff.id,
        payload: {
          'shift_id': shift.id,
          'counted': countedJson,
          'expected': {
            for (final method in PaymentMethod.values)
              method.name: summary.expected(method),
          },
        },
      );
      return closing;
    });
  }

  Future<OpenShift> _requireOpen() async {
    final shift = await current();
    if (shift == null) {
      throw const ShiftException('No hay un turno abierto.');
    }
    return shift;
  }

  void _requireCashRole(Staff staff) {
    if (!canHandleCash(staff.role)) {
      throw const ShiftException('Tu rol no maneja la caja.');
    }
  }
}
