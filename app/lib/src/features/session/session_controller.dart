import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api/api_errors.dart';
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
        return const NeedsLink(revoked: false);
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

  /// Refresca el comercio y las personas en segundo plano. Si la caja fue
  /// revocada, saca a quien este adentro.
  ///
  /// Tambien trae la carta si cambio (RF-002-07). La caja llama esto al
  /// arrancar y cada minuto.
  Future<void> refresh() async {
    LinkState result;
    try {
      result = await ref.read(linkServiceProvider).refresh();
    } on ApiException {
      // Error de la nube: se reintenta en la proxima vuelta.
      return;
    }
    if (result == LinkState.linked) {
      try {
        await ref.read(menuSyncProvider).sync();
      } on ApiUnauthenticated {
        await ref.read(localStoreProvider).setLinkState(LinkState.revoked);
        result = LinkState.revoked;
      } on ApiRegisterRevoked {
        await ref.read(localStoreProvider).setLinkState(LinkState.revoked);
        result = LinkState.revoked;
      } on ApiException {
        // Error de la nube: se reintenta en la proxima vuelta.
      }
    }
    if (result == LinkState.revoked) {
      state = AsyncData(await _fromStore());
    }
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
