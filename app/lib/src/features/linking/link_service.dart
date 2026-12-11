import '../../core/clock.dart';
import '../../data/api/api_client.dart';
import '../../data/secure/token_store.dart';
import '../session/local_store.dart';

/// Vincula la caja y mantiene al dia su copia del comercio (RF-001-09,
/// RF-001-12).
class LinkService {
  LinkService({
    required this.api,
    required this.tokens,
    required this.store,
    required this.appVersion,
    required this.platform,
    required this.deviceName,
    this.clock = systemClock,
  });

  final ApiClient api;
  final TokenStore tokens;
  final LocalStore store;
  final String appVersion;
  final String platform;
  final String deviceName;
  final Clock clock;

  /// Cambia el codigo del panel por el token de la caja. Lo pendiente en el
  /// outbox no se toca.
  Future<void> link(String code) async {
    final result = await api.link(
      code: code.trim(),
      deviceName: deviceName,
      platform: platform,
      appVersion: appVersion,
    );
    await tokens.write(result.token);
    await store.saveBootstrap(result.bootstrap, now: clock());
    await store.setLinkState(LinkState.linked);
  }

  /// Trae otra vez el comercio y sus personas. Sin red no pasa nada: la caja
  /// sigue con su copia. Si la nube dice que la caja fue revocada, lo anota
  /// y conserva todo lo pendiente (CA-001-04).
  Future<LinkState> refresh() async {
    final token = await tokens.read();
    if (token == null) {
      await store.setLinkState(LinkState.unlinked);
      return LinkState.unlinked;
    }
    try {
      await store.saveBootstrap(await api.bootstrap(token), now: clock());
      return LinkState.linked;
    } on ApiRegisterRevoked {
      await store.setLinkState(LinkState.revoked);
      return LinkState.revoked;
    } on ApiUnauthenticated {
      await store.setLinkState(LinkState.revoked);
      return LinkState.revoked;
    } on ApiOffline {
      return store.linkState();
    }
  }
}
