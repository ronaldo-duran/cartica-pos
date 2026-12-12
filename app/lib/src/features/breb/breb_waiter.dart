import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ulid.dart';
import '../orders/order_repository.dart';
import '../printing/print_service.dart';
import '../session/local_store.dart';
import '../session/providers.dart';
import 'sms_parser.dart';

enum BrebWaitStatus { waiting, paid, failed }

/// Un cobro Bre-B esperando el SMS del banco (RF-014-02). Guarda lo demas
/// del cobro (transferencia, datafono, efectivo) para cobrarlo todo junto
/// cuando llegue la confirmacion.
class BrebWait {
  const BrebWait({
    required this.id,
    required this.orderId,
    required this.orderNumber,
    required this.amount,
    required this.startedAt,
    required this.staff,
    this.transfer = 0,
    this.card = 0,
    this.cashTendered = 0,
    this.status = BrebWaitStatus.waiting,
    this.bySms = false,
    this.ambiguous = false,
    this.message,
  });

  final String id;
  final String orderId;
  final String orderNumber;
  final int amount;
  final DateTime startedAt;
  final Staff staff;
  final int transfer;
  final int card;
  final int cashTendered;
  final BrebWaitStatus status;

  /// Se confirmo con un SMS (y no a mano).
  final bool bySms;

  /// Habia otro cobro esperando el mismo valor: el cajero lo revisa
  /// (RF-014-03).
  final bool ambiguous;

  /// Por que fallo, o el aviso del recibo.
  final String? message;

  BrebWait copyWith({
    BrebWaitStatus? status,
    bool? bySms,
    bool? ambiguous,
    String? Function()? message,
  }) => BrebWait(
    id: id,
    orderId: orderId,
    orderNumber: orderNumber,
    amount: amount,
    startedAt: startedAt,
    staff: staff,
    transfer: transfer,
    card: card,
    cashTendered: cashTendered,
    status: status ?? this.status,
    bySms: bySms ?? this.bySms,
    ambiguous: ambiguous ?? this.ambiguous,
    message: message == null ? this.message : message(),
  );
}

/// Reglas de RF-014-02 y RF-014-03, sin estado para poder probarlas solas.
abstract final class BrebMatcher {
  /// Cuanto puede esperar un cobro un SMS.
  static const window = Duration(minutes: 15);

  /// Relojes del celular y del banco no coinciden al segundo.
  static const skew = Duration(minutes: 1);

  /// El cobro que confirma el SMS: mismo valor, SMS recibido despues de
  /// empezar a esperar y dentro de la ventana; si hay varios, el mas
  /// antiguo. `ambiguous` dice si habia mas de uno.
  static ({BrebWait wait, bool ambiguous})? match(
    Iterable<BrebWait> waits,
    BrebSms sms,
  ) {
    final candidates =
        waits
            .where(
              (w) =>
                  w.status == BrebWaitStatus.waiting &&
                  w.amount == sms.amount &&
                  !sms.receivedAt.isBefore(w.startedAt.subtract(skew)) &&
                  !sms.receivedAt.isAfter(w.startedAt.add(window)),
            )
            .toList()
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    if (candidates.isEmpty) {
      return null;
    }
    return (wait: candidates.first, ambiguous: candidates.length > 1);
  }

  static bool expired(BrebWait wait, DateTime now) =>
      now.isAfter(wait.startedAt.add(window));
}

final brebWaiterProvider = NotifierProvider<BrebWaiter, List<BrebWait>>(
  BrebWaiter.new,
);

/// Los cobros Bre-B que esperan su SMS en esta caja. Viven en memoria: si
/// la app se cierra, el cajero confirma a mano (RNF-014-02).
class BrebWaiter extends Notifier<List<BrebWait>> {
  final _used = <String>{};
  final _ids = UlidGenerator();
  Future<void> _printing = Future.value();

  /// Termina cuando salieron los recibos pendientes (para las pruebas).
  Future<void> get printed => _printing;

  @override
  List<BrebWait> build() => const [];

  BrebWait start({
    required Staff staff,
    required OrderView order,
    required int amount,
    int transfer = 0,
    int card = 0,
    int cashTendered = 0,
  }) {
    final wait = BrebWait(
      id: _ids.next(),
      orderId: order.id,
      orderNumber: order.number,
      amount: amount,
      startedAt: ref.read(clockProvider)(),
      staff: staff,
      transfer: transfer,
      card: card,
      cashTendered: cashTendered,
    );
    state = [
      for (final w in state)
        if (w.orderId != order.id || w.status != BrebWaitStatus.waiting) w,
      wait,
    ];
    return wait;
  }

  /// Llega un SMS ya leido. Devuelve el cobro que confirmo, o null.
  Future<BrebWait?> receive(BrebSms sms) async {
    if (_used.contains(sms.fingerprint) ||
        await ref.read(orderRepositoryProvider).smsAlreadyUsed(sms)) {
      return null;
    }
    final found = BrebMatcher.match(state, sms);
    if (found == null) {
      return null;
    }
    _used.add(sms.fingerprint);
    return _pay(
      found.wait.copyWith(ambiguous: found.ambiguous),
      BrebConfirmation.bySms(sms),
    );
  }

  /// El cajero vio el pago (por ejemplo en el celular del cliente)
  /// (RF-014-04).
  Future<BrebWait?> confirmManually(String id) async {
    final wait = _find(id);
    if (wait == null || wait.status != BrebWaitStatus.waiting) {
      return wait;
    }
    return _pay(wait, const BrebConfirmation.manual());
  }

  void cancel(String id) => state = [
    for (final w in state)
      if (w.id != id) w,
  ];

  BrebWait? _find(String id) => state.where((w) => w.id == id).firstOrNull;

  void _put(BrebWait wait) =>
      state = [for (final w in state) w.id == wait.id ? wait : w];

  Future<BrebWait> _pay(BrebWait wait, BrebConfirmation confirmation) async {
    final repo = ref.read(orderRepositoryProvider);
    final printer = ref.read(printServiceProvider);
    try {
      final before = await repo.get(wait.orderId);
      final unsent = before.lines.where((l) => !l.sent).toList();
      await repo.pay(
        staff: wait.staff,
        orderId: wait.orderId,
        transfer: wait.transfer,
        card: wait.card,
        cashTendered: wait.cashTendered,
        breb: wait.amount,
        brebConfirmation: confirmation,
      );
      final paid = wait.copyWith(
        status: BrebWaitStatus.paid,
        bySms: confirmation.sms != null,
      );
      _put(paid);
      // Un recibo que no sale no tumba los siguientes.
      _printing = _printing
          .then((_) => _print(paid, unsent.firstOrNull?.batch, printer, repo))
          .then<void>((_) {}, onError: (_) {});
      return paid;
    } on OrderException catch (e) {
      final failed = wait.copyWith(
        status: BrebWaitStatus.failed,
        message: () => e.message,
      );
      _put(failed);
      return failed;
    }
  }

  Future<void> _print(
    BrebWait wait,
    int? unsentBatch,
    PrintService printer,
    OrderRepository repo,
  ) async {
    final paid = await repo.get(wait.orderId);
    final failures = <PrintFailure>[
      if (unsentBatch != null) ...await printer.printBatch(paid, unsentBatch),
      ...await printer.printReceipt(paid, cashTendered: wait.cashTendered),
    ];
    if (failures.isNotEmpty && ref.mounted) {
      final current = _find(wait.id);
      if (current != null) {
        _put(
          current.copyWith(
            message: () =>
                'El recibo no salio por ${failures.first.printer}. '
                'Reimprimelo en Cobrados.',
          ),
        );
      }
    }
  }
}
