import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/ulid.dart';
import '../../data/db/database.dart';
import '../../money/payment_method.dart';
import '../breb/sms_parser.dart';
import '../events/event_recorder.dart';
import '../menu/menu_repository.dart';
import '../session/local_store.dart';
import '../shift/shift_repository.dart';
import 'order_math.dart';

const eventOrderCreated = 'order.created';
const eventItemAdded = 'order.item_added';
const eventItemRemoved = 'order.item_removed';
const eventOrderSent = 'order.sent';
const eventDiscountApplied = 'order.discount_applied';
const eventOrderPaid = 'order.paid';
const eventOrderVoided = 'order.voided';
const eventOrderCarriedOver = 'order.carried_over';
const eventBillRequested = 'order.bill_requested';
const eventTableChanged = 'order.table_changed';

enum OrderStatus { open, paid, voided }

/// Como se confirmo un pago Bre-B (RF-014-02, RF-014-04).
class BrebConfirmation {
  const BrebConfirmation.manual() : sms = null;
  const BrebConfirmation.bySms(BrebSms this.sms);

  final BrebSms? sms;

  String get kind => sms == null ? 'manual' : 'sms';
}

class OrderException implements Exception {
  const OrderException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Item como lo muestra la caja.
class OrderLine {
  const OrderLine({
    required this.id,
    required this.batch,
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    required this.modifiers,
    required this.note,
    required this.stationId,
    required this.sent,
  });

  final String id;
  final int batch;
  final String productId;
  final String name;
  final int unitPrice;
  final int quantity;
  final List<ChosenModifier> modifiers;
  final String? note;
  final String? stationId;
  final bool sent;

  int get total =>
      lineTotal(unitPrice: unitPrice, modifiers: modifiers, quantity: quantity);

  /// Para la red del local (spec 011).
  Map<String, Object?> toJson() => {
    'id': id,
    'batch': batch,
    'product_id': productId,
    'name': name,
    'unit_price': unitPrice,
    'quantity': quantity,
    'modifiers': [for (final m in modifiers) m.toJson()],
    'note': note,
    'station_id': stationId,
    'sent': sent,
  };

  static OrderLine fromJson(Map<String, Object?> json) => OrderLine(
    id: json['id']! as String,
    batch: json['batch']! as int,
    productId: json['product_id']! as String,
    name: json['name']! as String,
    unitPrice: json['unit_price']! as int,
    quantity: json['quantity']! as int,
    modifiers: [
      for (final m in json['modifiers']! as List<Object?>)
        ChosenModifier.fromJson(m! as Map<String, Object?>),
    ],
    note: json['note'] as String?,
    stationId: json['station_id'] as String?,
    sent: json['sent']! as bool,
  );
}

/// Pedido armado desde sus filas.
class OrderView {
  const OrderView({
    required this.id,
    required this.number,
    required this.kind,
    required this.status,
    required this.lines,
    required this.discount,
    required this.deliveryFee,
    required this.createdAt,
    this.shiftId,
    this.tableLabel,
    this.customerName,
    this.customerPhone,
    this.customerAddress,
    this.discountReason,
    this.voidReason,
    this.cashTendered = 0,
    this.billRequestedAt,
    this.createdById,
    this.createdByName,
  });

  final String id;
  final String number;
  final OrderKind kind;
  final OrderStatus status;
  final List<OrderLine> lines;
  final int discount;
  final int deliveryFee;
  final DateTime createdAt;
  final String? shiftId;
  final String? tableLabel;
  final String? customerName;
  final String? customerPhone;
  final String? customerAddress;
  final String? discountReason;
  final String? voidReason;

  /// Efectivo que entrego el cliente al cobrar.
  final int cashTendered;

  /// Cuando pidieron la cuenta; null si no la han pedido (RF-012-05).
  final DateTime? billRequestedAt;

  /// Quien abrio el pedido (RF-012-06).
  final String? createdById;
  final String? createdByName;

  int get subtotal => lines.fold(0, (sum, l) => sum + l.total);

  int get total => orderTotal(
    subtotal: subtotal,
    discount: discount,
    deliveryFee: deliveryFee,
  );

  bool get hasUnsent => lines.any((l) => !l.sent);

  bool get billRequested => billRequestedAt != null;

  /// Para la red del local (spec 011). Sin datos del domicilio: el mesero
  /// solo maneja mesas.
  Map<String, Object?> toJson() => {
    'id': id,
    'number': number,
    'kind': kind.name,
    'status': status.name,
    'table_label': tableLabel,
    'discount': discount,
    'delivery_fee': deliveryFee,
    'created_at': createdAt.toUtc().toIso8601String(),
    'bill_requested_at': billRequestedAt?.toUtc().toIso8601String(),
    'created_by_id': createdById,
    'created_by_name': createdByName,
    'lines': [for (final l in lines) l.toJson()],
  };

  static OrderView fromJson(Map<String, Object?> json) {
    final bill = json['bill_requested_at'] as String?;
    return OrderView(
      id: json['id']! as String,
      number: json['number']! as String,
      kind: OrderKind.values.byName(json['kind']! as String),
      status: OrderStatus.values.byName(json['status']! as String),
      tableLabel: json['table_label'] as String?,
      discount: json['discount']! as int,
      deliveryFee: json['delivery_fee']! as int,
      createdAt: DateTime.parse(json['created_at']! as String),
      billRequestedAt: bill == null ? null : DateTime.parse(bill),
      createdById: json['created_by_id'] as String?,
      createdByName: json['created_by_name'] as String?,
      lines: [
        for (final l in json['lines']! as List<Object?>)
          OrderLine.fromJson(l! as Map<String, Object?>),
      ],
    );
  }

  /// Como se nombra en la lista: "Mesa 4", "Domicilio Ana", "C1-0042".
  String get title => switch (kind) {
    OrderKind.table => 'Mesa $tableLabel',
    OrderKind.delivery => 'Domicilio $customerName',
    _ => '${kind.label} $number',
  };
}

/// Pedidos de la caja (spec 003). Cada paso se guarda con su evento en la
/// misma transaccion antes de mostrarse (RF-003-10); al reabrir la app los
/// pedidos estan como quedaron (RF-003-11).
class OrderRepository {
  OrderRepository(this._db, this._events, this._store, {UlidGenerator? ulids})
    : _ulids = ulids ?? UlidGenerator();

  static const sequenceKey = 'order_sequence';

  final AppDatabase _db;
  final EventRecorder _events;
  final LocalStore _store;
  final UlidGenerator _ulids;

  DateTime _now() => _events.clock();

  /// Crea el pedido con su numero (RF-003-01, RF-003-04, RF-003-08).
  Future<OrderView> create({
    required Staff staff,
    required OrderKind kind,
    String? tableLabel,
    String? customerName,
    String? customerPhone,
    String? customerAddress,
    int deliveryFee = 0,
  }) async {
    _requireTaker(staff);
    final table = tableLabel?.trim();
    if (kind == OrderKind.table && (table == null || table.isEmpty)) {
      throw const OrderException('Escribe el numero o nombre de la mesa.');
    }
    final name = customerName?.trim() ?? '';
    final phone = customerPhone?.trim() ?? '';
    final address = customerAddress?.trim() ?? '';
    if (kind == OrderKind.delivery &&
        (name.isEmpty || phone.isEmpty || address.isEmpty)) {
      throw const OrderException(
        'El domicilio necesita nombre, telefono y direccion.',
      );
    }
    if (deliveryFee < 0 || (kind != OrderKind.delivery && deliveryFee != 0)) {
      throw const OrderException('El valor del domicilio no es valido.');
    }
    final info = await _store.registerInfo();
    if (info == null) {
      throw const OrderException('La caja no esta vinculada.');
    }

    return _db.transaction(() async {
      final shift = await _openShift();
      if (kind == OrderKind.table) {
        final busy =
            await (_db.select(_db.orders)..where(
                  (o) =>
                      o.status.equals(OrderStatus.open.name) &
                      o.kind.equals(OrderKind.table.name) &
                      o.tableLabel.equals(table!),
                ))
                .getSingleOrNull();
        if (busy != null) {
          throw OrderException('La mesa $table ya tiene un pedido abierto.');
        }
      }
      final sequence =
          (int.tryParse(await _db.readSetting(sequenceKey) ?? '') ?? 0) + 1;
      await _db.writeSetting(sequenceKey, '$sequence');
      final id = _ulids.next();
      final number = orderNumber(info.prefix, sequence);
      final isDelivery = kind == OrderKind.delivery;
      await _db
          .into(_db.orders)
          .insert(
            OrdersCompanion.insert(
              id: id,
              number: number,
              sequence: sequence,
              shiftId: Value(shift),
              kind: kind.name,
              tableLabel: Value(kind == OrderKind.table ? table : null),
              customerName: Value(isDelivery ? name : null),
              customerPhone: Value(isDelivery ? phone : null),
              customerAddress: Value(isDelivery ? address : null),
              deliveryFee: Value(deliveryFee),
              status: OrderStatus.open.name,
              createdBy: staff.id,
              createdAt: _now(),
            ),
          );
      await _events.record(
        type: eventOrderCreated,
        staffId: staff.id,
        payload: {
          'order_id': id,
          'number': number,
          'sequence': sequence,
          'shift_id': shift,
          'kind': kind.name,
          'table_label': kind == OrderKind.table ? table : null,
          'customer': isDelivery
              ? {'name': name, 'phone': phone, 'address': address}
              : null,
          'delivery_fee': deliveryFee,
        },
      );
      return get(id);
    });
  }

  /// Agrega un producto validando los adicionales (RF-003-02, CA-003-03).
  Future<void> addItem({
    required Staff staff,
    required String orderId,
    required MenuProduct product,
    int quantity = 1,
    List<String> optionIds = const [],
    String? note,
  }) async {
    _requireTaker(staff);
    if (product.isSoldOut) {
      throw OrderException('${product.name} esta agotado.');
    }
    if (quantity < 1 || quantity > 99) {
      throw const OrderException('La cantidad va de 1 a 99.');
    }
    final chosen = validateModifiers(product, optionIds);
    final cleanNote = note?.trim();

    await _db.transaction(() async {
      await _requireOpen(orderId);
      final batch = await _currentBatch(orderId);
      final id = _ulids.next();
      await _db
          .into(_db.orderItems)
          .insert(
            OrderItemsCompanion.insert(
              id: id,
              orderId: orderId,
              batch: batch,
              productId: product.id,
              name: product.name,
              unitPrice: product.price,
              quantity: quantity,
              modifiers: jsonEncode([for (final m in chosen) m.toJson()]),
              note: Value(
                cleanNote == null || cleanNote.isEmpty ? null : cleanNote,
              ),
              stationId: Value(product.stationId),
              createdAt: _now(),
            ),
          );
      // Si piden algo mas, la cuenta pedida ya no vale (RF-012-05).
      await (_db.update(_db.orders)..where((o) => o.id.equals(orderId))).write(
        const OrdersCompanion(billRequestedAt: Value(null)),
      );
      await _events.record(
        type: eventItemAdded,
        staffId: staff.id,
        payload: {
          'order_id': orderId,
          'item_id': id,
          'batch': batch,
          'product_id': product.id,
          'name': product.name,
          'unit_price': product.price,
          'quantity': quantity,
          'modifiers': [for (final m in chosen) m.toJson()],
          'note': cleanNote == null || cleanNote.isEmpty ? null : cleanNote,
          'station_id': product.stationId,
        },
      );
    });
  }

  /// Revisa minimo y maximo de cada grupo y que las opciones sean del
  /// producto. Devuelve los adicionales con nombre y precio.
  static List<ChosenModifier> validateModifiers(
    MenuProduct product,
    List<String> optionIds,
  ) {
    if (optionIds.toSet().length != optionIds.length) {
      throw const OrderException('Un adicional esta repetido.');
    }
    final chosen = <ChosenModifier>[];
    final used = <String>{};
    for (final group in product.modifierGroups) {
      final picked = [
        for (final o in group.options)
          if (optionIds.contains(o.id)) o,
      ];
      if (picked.length < group.minChoices) {
        throw OrderException(
          '${group.name}: elige al menos ${group.minChoices}.',
        );
      }
      if (picked.length > group.maxChoices) {
        throw OrderException('${group.name}: maximo ${group.maxChoices}.');
      }
      for (final o in picked) {
        used.add(o.id);
        chosen.add(
          ChosenModifier(optionId: o.id, name: o.name, price: o.price),
        );
      }
    }
    if (used.length != optionIds.length) {
      throw const OrderException('Ese adicional no es de este producto.');
    }
    return chosen;
  }

  /// Quita un item. Si ya salio en comanda es una anulacion: pide motivo
  /// y rol de caja (RF-006-04, RF-006-05).
  Future<void> removeItem({
    required Staff staff,
    required String itemId,
    String? reason,
  }) async {
    _requireTaker(staff);
    await _db.transaction(() async {
      final item = await (_db.select(
        _db.orderItems,
      )..where((i) => i.id.equals(itemId))).getSingleOrNull();
      if (item == null || item.removedAt != null) {
        throw const OrderException('Ese item ya no esta en el pedido.');
      }
      await _requireOpen(item.orderId);
      final sent = item.sentAt != null;
      final why = reason?.trim() ?? '';
      if (sent && !canHandleCash(staff.role)) {
        throw const OrderException(
          'Lo que ya salio a cocina solo lo anula el dueno o el cajero.',
        );
      }
      if (sent && why.isEmpty) {
        throw const OrderException(
          'Ese item ya salio a cocina: escribe el motivo.',
        );
      }
      await (_db.update(
        _db.orderItems,
      )..where((i) => i.id.equals(itemId))).write(
        OrderItemsCompanion(
          removedAt: Value(_now()),
          removedReason: Value(why.isEmpty ? null : why),
        ),
      );
      await _events.record(
        type: eventItemRemoved,
        staffId: staff.id,
        payload: {
          'order_id': item.orderId,
          'item_id': itemId,
          'was_sent': sent,
          'reason': why.isEmpty ? null : why,
        },
      );
    });
  }

  /// Envia la tanda actual a cocina. Devuelve el numero de tanda para la
  /// comanda (spec 005), o null si no habia nada nuevo.
  Future<int?> send({required Staff staff, required String orderId}) async {
    _requireTaker(staff);
    return _db.transaction(() => _send(staff, orderId));
  }

  Future<int?> _send(Staff staff, String orderId) async {
    await _requireOpen(orderId);
    final unsent =
        await (_db.select(_db.orderItems)..where(
              (i) =>
                  i.orderId.equals(orderId) &
                  i.sentAt.isNull() &
                  i.removedAt.isNull(),
            ))
            .get();
    if (unsent.isEmpty) {
      return null;
    }
    final batch = unsent.first.batch;
    await (_db.update(_db.orderItems)
          ..where((i) => i.orderId.equals(orderId) & i.sentAt.isNull()))
        .write(OrderItemsCompanion(sentAt: Value(_now())));
    await _events.record(
      type: eventOrderSent,
      staffId: staff.id,
      payload: {
        'order_id': orderId,
        'batch': batch,
        'item_ids': [for (final i in unsent) i.id],
      },
    );
    return batch;
  }

  /// Abre la mesa o devuelve su pedido si ya esta abierta: dos meseros nunca
  /// abren dos pedidos para la misma mesa (RF-011-06, CA-012-01).
  Future<OrderView> openTable({
    required Staff staff,
    required String tableLabel,
  }) async {
    _requireTaker(staff);
    final existing = await _openForTable(tableLabel.trim());
    if (existing != null) {
      return _view(existing);
    }
    return create(staff: staff, kind: OrderKind.table, tableLabel: tableLabel);
  }

  /// Pide la cuenta (RF-012-05). Pedirla otra vez no cambia nada.
  Future<OrderView> requestBill({
    required Staff staff,
    required String orderId,
  }) async {
    _requireTaker(staff);
    return _db.transaction(() async {
      await _requireOpen(orderId);
      final row = await (_db.select(
        _db.orders,
      )..where((o) => o.id.equals(orderId))).getSingle();
      if (row.billRequestedAt == null) {
        await (_db.update(_db.orders)..where((o) => o.id.equals(orderId)))
            .write(OrdersCompanion(billRequestedAt: Value(_now())));
        await _events.record(
          type: eventBillRequested,
          staffId: staff.id,
          payload: {'order_id': orderId},
        );
      }
      return get(orderId);
    });
  }

  /// Pasa un pedido de mesa a otra mesa libre (RF-012-07).
  Future<OrderView> moveTable({
    required Staff staff,
    required String orderId,
    required String tableLabel,
  }) async {
    _requireTaker(staff);
    final to = tableLabel.trim();
    if (to.isEmpty) {
      throw const OrderException('Escribe el numero o nombre de la mesa.');
    }
    return _db.transaction(() async {
      await _requireOpen(orderId);
      final row = await (_db.select(
        _db.orders,
      )..where((o) => o.id.equals(orderId))).getSingle();
      if (row.kind != OrderKind.table.name) {
        throw const OrderException('Solo un pedido de mesa cambia de mesa.');
      }
      if (row.tableLabel == to) {
        return get(orderId);
      }
      if (await _openForTable(to) != null) {
        throw OrderException('La mesa $to ya tiene un pedido abierto.');
      }
      await (_db.update(_db.orders)..where((o) => o.id.equals(orderId))).write(
        OrdersCompanion(tableLabel: Value(to)),
      );
      await _events.record(
        type: eventTableChanged,
        staffId: staff.id,
        payload: {'order_id': orderId, 'from': row.tableLabel, 'to': to},
      );
      return get(orderId);
    });
  }

  Future<Order?> _openForTable(String label) =>
      (_db.select(_db.orders)
            ..where(
              (o) =>
                  o.status.equals(OrderStatus.open.name) &
                  o.kind.equals(OrderKind.table.name) &
                  o.tableLabel.equals(label),
            )
            ..limit(1))
          .getSingleOrNull();

  /// Descuento manual con motivo, solo el dueno (RF-003-09, PA-003-02).
  Future<void> applyDiscount({
    required Staff staff,
    required String orderId,
    required DiscountKind kind,
    required int value,
    required String reason,
  }) async {
    if (staff.role != 'owner') {
      throw const OrderException('Solo el dueno aplica descuentos.');
    }
    if (reason.trim().isEmpty) {
      throw const OrderException('Escribe el motivo del descuento.');
    }
    if (value <= 0 || (kind == DiscountKind.percent && value > 100)) {
      throw const OrderException('El descuento no es valido.');
    }
    await _db.transaction(() async {
      await _requireOpen(orderId);
      final order = await get(orderId);
      final amount = discountAmount(
        subtotal: order.subtotal,
        kind: kind,
        value: value,
      );
      await (_db.update(_db.orders)..where((o) => o.id.equals(orderId))).write(
        OrdersCompanion(
          discount: Value(amount),
          discountReason: Value(reason.trim()),
        ),
      );
      await _events.record(
        type: eventDiscountApplied,
        staffId: staff.id,
        payload: {
          'order_id': orderId,
          'kind': kind.name,
          'value': value,
          'amount': amount,
          'reason': reason.trim(),
        },
      );
    });
  }

  /// Cobra con uno o varios medios (RF-003-07). Lo que falte por enviar a
  /// cocina sale antes de cobrar.
  Future<Settlement> pay({
    required Staff staff,
    required String orderId,
    int transfer = 0,
    int card = 0,
    int cashTendered = 0,
    int breb = 0,
    BrebConfirmation? brebConfirmation,
  }) async {
    if (!canHandleCash(staff.role)) {
      throw const OrderException('Tu rol no cobra.');
    }
    if (breb > 0 && brebConfirmation == null) {
      throw const OrderException('Falta confirmar el pago Bre-B.');
    }
    return _db.transaction(() async {
      final shift = await _openShift();
      await _requireOpen(orderId);
      final order = await get(orderId);
      if (order.lines.isEmpty) {
        throw const OrderException('El pedido esta vacio.');
      }
      final settlement = Settlement(
        total: order.total,
        transfer: transfer,
        card: card,
        cashTendered: cashTendered,
        breb: breb,
      );
      final problem = settlement.problem;
      if (problem != null) {
        throw OrderException(problem);
      }
      await _send(staff, orderId);

      final payments = <Map<String, Object?>>[];
      for (final (method, amount) in [
        (PaymentMethod.cash, settlement.cash),
        (PaymentMethod.transfer, transfer),
        (PaymentMethod.card, card),
        (PaymentMethod.breb, breb),
      ]) {
        if (amount <= 0) {
          continue;
        }
        final isBreb = method == PaymentMethod.breb;
        final sms = isBreb ? brebConfirmation?.sms : null;
        await _db
            .into(_db.payments)
            .insert(
              PaymentsCompanion.insert(
                id: _ulids.next(),
                orderId: orderId,
                shiftId: shift,
                method: method.name,
                amount: amount,
                createdAt: _now(),
                confirmation: Value(isBreb ? brebConfirmation?.kind : null),
                smsSender: Value(sms?.sender),
                smsReceivedAt: Value(sms?.receivedAt),
                smsReference: Value(sms?.reference),
              ),
            );
        payments.add({
          'method': method.name,
          'amount': amount,
          if (isBreb) ...{
            'confirmation': brebConfirmation?.kind,
            'sms': sms == null
                ? null
                : {
                    'sender': sms.sender,
                    'received_at': sms.receivedAt.toUtc().toIso8601String(),
                    'reference_last4': sms.reference,
                  },
          },
        });
      }
      await (_db.update(_db.orders)..where((o) => o.id.equals(orderId))).write(
        OrdersCompanion(
          status: Value(OrderStatus.paid.name),
          paidAt: Value(_now()),
          cashTendered: Value(cashTendered),
          shiftId: Value(shift),
        ),
      );
      await _events.record(
        type: eventOrderPaid,
        staffId: staff.id,
        payload: {
          'order_id': orderId,
          'shift_id': shift,
          'total': order.total,
          'payments': payments,
          'cash_tendered': cashTendered,
          'change': settlement.change,
        },
      );
      return settlement;
    });
  }

  /// Anula con motivo. Abierto: dueno o cajero. Cobrado: solo el dueno
  /// (PA-006-01). Nada se borra (CA-006-02).
  Future<void> voidOrder({
    required Staff staff,
    required String orderId,
    required String reason,
  }) async {
    _requireSeller(staff);
    if (reason.trim().isEmpty) {
      throw const OrderException('Escribe el motivo de la anulacion.');
    }
    await _db.transaction(() async {
      final order = await get(orderId);
      if (order.status == OrderStatus.voided) {
        throw const OrderException('El pedido ya estaba anulado.');
      }
      if (order.status == OrderStatus.paid && staff.role != 'owner') {
        throw const OrderException('Un pedido cobrado solo lo anula el dueno.');
      }
      await (_db.update(_db.orders)..where((o) => o.id.equals(orderId))).write(
        OrdersCompanion(
          status: Value(OrderStatus.voided.name),
          voidReason: Value(reason.trim()),
        ),
      );
      await _events.record(
        type: eventOrderVoided,
        staffId: staff.id,
        payload: {
          'order_id': orderId,
          'was_paid': order.status == OrderStatus.paid,
          'reason': reason.trim(),
        },
      );
    });
  }

  /// Pasa los pedidos abiertos del turno al siguiente (RF-006-08).
  Future<int> carryOver({required Staff staff, required String shiftId}) async {
    _requireSeller(staff);
    return _db.transaction(() async {
      final open =
          await (_db.select(_db.orders)..where(
                (o) =>
                    o.status.equals(OrderStatus.open.name) &
                    o.shiftId.equals(shiftId),
              ))
              .get();
      for (final order in open) {
        await (_db.update(_db.orders)..where((o) => o.id.equals(order.id)))
            .write(const OrdersCompanion(shiftId: Value(null)));
        await _events.record(
          type: eventOrderCarriedOver,
          staffId: staff.id,
          payload: {'order_id': order.id, 'from_shift_id': shiftId},
        );
      }
      return open.length;
    });
  }

  /// El turno nuevo adopta los pedidos que se pasaron del anterior. La nube
  /// hace lo mismo al recibir `shift.opened`.
  Future<void> adopt(String shiftId) =>
      (_db.update(_db.orders)..where(
            (o) => o.status.equals(OrderStatus.open.name) & o.shiftId.isNull(),
          ))
          .write(OrdersCompanion(shiftId: Value(shiftId)));

  /// Pedidos abiertos, para la lista de mesas (RF-003-06).
  Future<List<OrderView>> openOrders() async {
    final rows =
        await (_db.select(_db.orders)
              ..where((o) => o.status.equals(OrderStatus.open.name))
              ..orderBy([(o) => OrderingTerm.asc(o.sequence)]))
            .get();
    return [for (final r in rows) await _view(r)];
  }

  /// Pedidos cobrados en el turno, para anular uno si hace falta.
  Future<List<OrderView>> paidInShift(String shiftId) async {
    final rows =
        await (_db.select(_db.orders)
              ..where(
                (o) =>
                    o.status.equals(OrderStatus.paid.name) &
                    o.shiftId.equals(shiftId),
              )
              ..orderBy([(o) => OrderingTerm.desc(o.sequence)]))
            .get();
    return [for (final r in rows) await _view(r)];
  }

  /// Un SMS ya confirmo un pago guardado (RF-014-02), aun si la app se
  /// cerro entre tanto.
  Future<bool> smsAlreadyUsed(BrebSms sms) async {
    final row =
        await (_db.select(_db.payments)
              ..where(
                (p) =>
                    p.smsSender.equals(sms.sender) &
                    p.smsReceivedAt.equals(sms.receivedAt) &
                    p.amount.equals(sms.amount),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<OrderView> get(String orderId) async {
    final row = await (_db.select(
      _db.orders,
    )..where((o) => o.id.equals(orderId))).getSingleOrNull();
    if (row == null) {
      throw const OrderException('Ese pedido no existe.');
    }
    return _view(row);
  }

  Future<OrderView> _view(Order row) async {
    final items =
        await (_db.select(_db.orderItems)
              ..where((i) => i.orderId.equals(row.id) & i.removedAt.isNull())
              ..orderBy([(i) => OrderingTerm.asc(i.id)]))
            .get();
    final creator = await (_db.select(
      _db.staffMembers,
    )..where((m) => m.id.equals(row.createdBy))).getSingleOrNull();
    return OrderView(
      id: row.id,
      number: row.number,
      billRequestedAt: row.billRequestedAt,
      createdById: row.createdBy,
      createdByName: creator?.name,
      kind: OrderKind.values.byName(row.kind),
      status: OrderStatus.values.byName(row.status),
      shiftId: row.shiftId,
      tableLabel: row.tableLabel,
      customerName: row.customerName,
      customerPhone: row.customerPhone,
      customerAddress: row.customerAddress,
      discount: row.discount,
      discountReason: row.discountReason,
      deliveryFee: row.deliveryFee,
      voidReason: row.voidReason,
      cashTendered: row.cashTendered ?? 0,
      createdAt: row.createdAt,
      lines: [
        for (final i in items)
          OrderLine(
            id: i.id,
            batch: i.batch,
            productId: i.productId,
            name: i.name,
            unitPrice: i.unitPrice,
            quantity: i.quantity,
            modifiers: [
              for (final m in jsonDecode(i.modifiers) as List<Object?>)
                ChosenModifier.fromJson(m! as Map<String, Object?>),
            ],
            note: i.note,
            stationId: i.stationId,
            sent: i.sentAt != null,
          ),
      ],
    );
  }

  Future<int> _currentBatch(String orderId) async {
    final sent =
        await (_db.select(_db.orderItems)
              ..where((i) => i.orderId.equals(orderId) & i.sentAt.isNotNull())
              ..orderBy([(i) => OrderingTerm.desc(i.batch)])
              ..limit(1))
            .getSingleOrNull();
    return (sent?.batch ?? 0) + 1;
  }

  Future<String> _openShift() async {
    final shift =
        await (_db.select(_db.shifts)
              ..where((s) => s.closedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    if (shift == null) {
      throw const OrderException('Abre un turno para vender.');
    }
    return shift.id;
  }

  Future<void> _requireOpen(String orderId) async {
    final order = await (_db.select(
      _db.orders,
    )..where((o) => o.id.equals(orderId))).getSingleOrNull();
    if (order == null) {
      throw const OrderException('Ese pedido no existe.');
    }
    if (order.status != OrderStatus.open.name) {
      throw const OrderException('El pedido ya no esta abierto.');
    }
  }

  void _requireTaker(Staff staff) {
    if (!canTakeOrders(staff.role)) {
      throw const OrderException('Tu rol no toma pedidos.');
    }
  }

  void _requireSeller(Staff staff) {
    if (!canHandleCash(staff.role)) {
      throw const OrderException('Tu rol no toma pedidos.');
    }
  }
}

/// Pagos Bre-B del turno por como se confirmaron (RF-014-07).
Future<({int sms, int manual})> brebSplit(
  AppDatabase db,
  String shiftId,
) async {
  final rows =
      await (db.select(db.payments).join([
            innerJoin(db.orders, db.orders.id.equalsExp(db.payments.orderId)),
          ])..where(
            db.payments.shiftId.equals(shiftId) &
                db.payments.method.equals(PaymentMethod.breb.name) &
                db.orders.status.equals(OrderStatus.paid.name),
          ))
          .get();
  final sms = rows
      .where((r) => r.readTable(db.payments).confirmation == 'sms')
      .length;
  return (sms: sms, manual: rows.length - sms);
}

/// Ventas del turno desde los pagos de pedidos no anulados (RF-006-07).
class OrderSalesLedger implements SalesLedger {
  OrderSalesLedger(this._db, this._orders);

  final AppDatabase _db;
  final OrderRepository _orders;

  @override
  Future<Map<PaymentMethod, int>> salesByMethod(String shiftId) async {
    final query =
        _db.select(_db.payments).join([
          innerJoin(_db.orders, _db.orders.id.equalsExp(_db.payments.orderId)),
        ])..where(
          _db.payments.shiftId.equals(shiftId) &
              _db.orders.status.equals(OrderStatus.voided.name).not(),
        );
    final totals = <PaymentMethod, int>{};
    for (final row in await query.get()) {
      final p = row.readTable(_db.payments);
      final method = PaymentMethod.values.byName(p.method);
      totals[method] = (totals[method] ?? 0) + p.amount;
    }
    return totals;
  }

  @override
  Future<int> openOrders(String shiftId) async {
    final count = _db.orders.id.count();
    final query = _db.selectOnly(_db.orders)
      ..addColumns([count])
      ..where(
        _db.orders.status.equals(OrderStatus.open.name) &
            _db.orders.shiftId.equals(shiftId),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  @override
  Future<void> onShiftOpened(String shiftId) => _orders.adopt(shiftId);
}
