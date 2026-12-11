import '../../core/clock.dart';
import '../../data/api/api_errors.dart';
import '../linking/link_service.dart';
import '../menu/menu_sync.dart';
import '../session/local_store.dart';
import '../updates/update_service.dart';
import 'outbox_uploader.dart';

/// Como termino una vuelta de sincronizacion.
enum SyncOutcome { ok, offline, revoked, outdated, error }

/// Una vuelta: primero sube lo pendiente (spec 004) y, si toca, refresca el
/// comercio, las personas y la carta (specs 001 y 002).
///
/// Lo pendiente nunca se borra por un error: se reintenta en la siguiente
/// vuelta (RNF-004-01).
class SyncService {
  SyncService({
    required this.uploader,
    required this.link,
    required this.menu,
    required this.store,
    this.clock = systemClock,
    this.fullEvery = const Duration(minutes: 1),
    this.updates,
  });

  final OutboxUploader uploader;
  final LinkService link;
  final MenuSync menu;
  final LocalStore store;
  final Clock clock;

  /// Revisa versiones nuevas cada 6 horas (spec 009).
  final UpdateService? updates;

  /// Cada cuanto se pide tambien bootstrap y carta.
  final Duration fullEvery;
  DateTime? _lastFull;

  Future<SyncOutcome> run() async {
    if (await store.linkState() != LinkState.linked) {
      return SyncOutcome.revoked;
    }
    try {
      // Un error de la nube al subir no frena la carta ni las personas: la
      // caja sigue al dia y reintenta la subida en la siguiente vuelta.
      var uploaded = true;
      try {
        await uploader.uploadAll();
      } on ApiServerError {
        uploaded = false;
      } on ApiValidation {
        uploaded = false;
      }
      final now = clock();
      if (_lastFull == null || now.difference(_lastFull!) >= fullEvery) {
        if (await link.refresh() == LinkState.revoked) {
          return SyncOutcome.revoked;
        }
        await menu.sync();
        _lastFull = now;
        try {
          await updates?.checkIfDue();
        } on ApiException {
          // Revisar versiones nunca frena la sincronizacion.
        }
      }
      if (!uploaded) {
        return SyncOutcome.error;
      }
      await store.setLastSyncAt(clock());
      return SyncOutcome.ok;
    } on ApiOffline {
      return SyncOutcome.offline;
    } on ApiAppOutdated {
      // La nube ya no acepta esta version: se trae de una la nueva.
      try {
        await updates?.checkIfDue(force: true);
      } on ApiException {
        // Sin red o sin nube: queda el aviso de version vieja.
      }
      return SyncOutcome.outdated;
    } on ApiRegisterRevoked {
      await store.setLinkState(LinkState.revoked);
      return SyncOutcome.revoked;
    } on ApiUnauthenticated {
      await store.setLinkState(LinkState.revoked);
      return SyncOutcome.revoked;
    } on ApiServerError {
      return SyncOutcome.error;
    } on ApiValidation {
      return SyncOutcome.error;
    }
  }
}
