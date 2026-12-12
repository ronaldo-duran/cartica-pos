import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../lan/lan_client.dart';
import '../lan/principal_controller.dart';
import '../sync/sync_service.dart';
import '../sync/sync_status.dart';
import 'local_store.dart';
import 'providers.dart';

/// En que punto esta la caja.
sealed class SessionState {
  const SessionState();
}

/// Falta vincular la caja. `revoked` si el dueno la revoco (CA-001-04).
class NeedsLink extends SessionState {
  const NeedsLink({required this.revoked, this.pendingEvents = 0});

  final bool revoked;
  final int pendingEvents;
}

/// Caja vinculada, esperando un PIN.
class NeedsPin extends SessionState {
  const NeedsPin(this.info);

  final RegisterInfo info;
}

/// Una persona esta usando la caja; lo que haga queda a su nombre
/// (CA-001-03).
class SignedIn extends SessionState {
  const SignedIn(this.staff, this.info);

  final Staff staff;
  final RegisterInfo info;
}

/// Este equipo es el celular de un mesero emparejado con la caja principal
/// (spec 012). No habla con la nube.
class WaiterPaired extends SessionState {
  const WaiterPaired(this.link);

  final WaiterLink link;
}

final sessionProvider = AsyncNotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

class SessionController extends AsyncNotifier<SessionState> {
  @override
  Future<SessionState> build() async {
    final state = await _fromStore();
    if (state is NeedsPin) {
      unawaited(refresh());
    }
    return state;
  }

  Future<SessionState> _fromStore() async {
    final store = ref.read(localStoreProvider);
    switch (await store.linkState()) {
      case LinkState.unlinked:
        final waiter = await ref.read(waiterLinkStoreProvider).read();
        return waiter == null
            ? const NeedsLink(revoked: false)
            : WaiterPaired(waiter);
      case LinkState.revoked:
        return NeedsLink(
          revoked: true,
          pendingEvents: await store.pendingEvents(),
        );
      case LinkState.linked:
        final info = await store.registerInfo();
        return info == null ? const NeedsLink(revoked: false) : NeedsPin(info);
    }
  }

  /// Vincula con el codigo del panel. Los errores los muestra la pantalla.
  Future<void> link(String code) async {
    await ref.read(linkServiceProvider).link(code);
    state = AsyncData(await _fromStore());
    unawaited(refresh());
  }

  /// Una vuelta de sincronizacion: sube lo pendiente y refresca comercio,
  /// personas y carta (specs 001, 002 y 004). Si la caja fue revocada, saca a
  /// quien este adentro. Devuelve true si la vuelta salio bien.
  Future<bool> refresh() async {
    final outcome = await ref.read(syncServiceProvider).run();
    await ref.read(syncStatusProvider.notifier).reload(outcome);
    if (outcome == SyncOutcome.revoked && ref.mounted) {
      final next = await _fromStore();
      if (next is NeedsLink) {
        state = AsyncData(next);
      }
    }
    return outcome == SyncOutcome.ok;
  }

  /// El celular quedo emparejado como de mesero (RF-012-02).
  Future<void> pairWaiter(WaiterLink link) async {
    await ref.read(waiterLinkStoreProvider).write(link);
    state = AsyncData(WaiterPaired(link));
  }

  /// Olvida la caja principal: el dueno lo quito o se cambio de caja.
  Future<void> unpairWaiter() async {
    await ref.read(waiterLinkStoreProvider).clear();
    state = const AsyncData(NeedsLink(revoked: false));
  }

  void signIn(Staff staff) {
    final current = state.value;
    if (current is NeedsPin) {
      state = AsyncData(SignedIn(staff, current.info));
    }
  }

  void signOut() {
    final current = state.value;
    if (current is SignedIn) {
      state = AsyncData(NeedsPin(current.info));
    }
  }
}
