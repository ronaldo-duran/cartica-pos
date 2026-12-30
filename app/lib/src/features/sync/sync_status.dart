import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/providers.dart';
import 'sync_service.dart';

/// Lo que la caja muestra de la sincronizacion en todo momento (RF-004-07).
class SyncStatus {
  const SyncStatus({
    this.outcome,
    this.pending = 0,
    this.quarantined = 0,
    this.pendingSales = 0,
    this.lastSyncAt,
    this.now,
  });

  /// Resultado de la ultima vuelta; `null` si aun no corre ninguna.
  final SyncOutcome? outcome;
  final int pending;
  final int quarantined;

  /// Ventas cobradas que faltan por subir (RF-018-09).
  final int pendingSales;
  final DateTime? lastSyncAt;
  final DateTime? now;

  bool get online => outcome == SyncOutcome.ok;

  bool get outdated => outcome == SyncOutcome.outdated;

  /// Mas de 24 horas sin sincronizar (RF-004-08).
  bool get stale {
    final last = lastSyncAt;
    final current = now;
    if (last == null || current == null) {
      return false;
    }
    return current.difference(last) > const Duration(hours: 24);
  }
}

final syncStatusProvider = NotifierProvider<SyncStatusController, SyncStatus>(
  SyncStatusController.new,
);

class SyncStatusController extends Notifier<SyncStatus> {
  @override
  SyncStatus build() => const SyncStatus();

  /// Relee los contadores. Si [outcome] es null conserva el ultimo.
  Future<void> reload([SyncOutcome? outcome]) async {
    final store = ref.read(localStoreProvider);
    final pending = await store.pendingEvents();
    final quarantined = await store.quarantinedEvents();
    final pendingSales = await store.pendingSales();
    final lastSyncAt = await store.lastSyncAt();
    if (!ref.mounted) {
      return;
    }
    state = SyncStatus(
      outcome: outcome ?? state.outcome,
      pending: pending - quarantined,
      quarantined: quarantined,
      pendingSales: pendingSales,
      lastSyncAt: lastSyncAt,
      now: ref.read(clockProvider)(),
    );
  }
}
