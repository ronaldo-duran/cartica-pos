import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/sync/sync_service.dart';
import '../../features/sync/sync_status.dart';
import '../theme/cartica_theme.dart';

/// Marco de todas las pantallas: barra de arriba con el estado de la
/// conexion y, debajo, el aviso si no hay internet (RF-018-09).
class CarticaScaffold extends StatelessWidget {
  const CarticaScaffold({
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.banners = const [],
    this.showConnection = true,
    this.toastLift = 0,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// Avisos que van debajo de la barra, como una version nueva.
  final List<Widget> banners;

  /// false en el celular del mesero: su conexion es con la caja principal.
  final bool showConnection;
  final Widget child;

  /// Alto de la barra de botones de abajo, para que un aviso no la tape.
  final double toastLift;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final wide = isWide(context);
    final canPop = Navigator.of(context).canPop();
    return Theme(
      data: toastTheme(context, lift: toastLift),
      child: Scaffold(
        backgroundColor: c.sunken,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: wide ? 72 : 64,
                padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(bottom: BorderSide(color: c.line)),
                ),
                child: Row(
                  children: [
                    if (canPop) const BackButton(),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: wide
                                    ? 22
                                    : canPop
                                    ? 18
                                    : 20,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                          ),
                          if (wide && subtitle != null) ...[
                            const SizedBox(width: 14),
                            Flexible(
                              child: Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 15, color: c.muted),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ...actions,
                    if (showConnection)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.44,
                        ),
                        child: const ConnectionBadge(),
                      ),
                  ],
                ),
              ),
              if (showConnection) const ConnectionNotice(),
              ...banners,
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

bool _offline(SyncStatus s) =>
    s.outcome == SyncOutcome.offline || s.outcome == SyncOutcome.error;

/// En linea o sin internet, lo pendiente y la ultima sincronizacion, siempre
/// a la vista (RF-004-07, RF-018-09).
class ConnectionBadge extends ConsumerWidget {
  const ConnectionBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final c = CarticaColors.of(context);
    final (icon, label, color) = switch (status) {
      SyncStatus(outdated: true) => (
        Icons.system_update_outlined,
        'Actualiza la app',
        c.brandText,
      ),
      SyncStatus(online: true) => (Icons.cloud_done_outlined, 'En línea', c.ok),
      SyncStatus(outcome: SyncOutcome.offline) => (
        Icons.cloud_off_outlined,
        'Sin internet',
        c.warnInk,
      ),
      SyncStatus(outcome: SyncOutcome.error) => (
        Icons.cloud_off_outlined,
        'Sin conexión',
        c.warnInk,
      ),
      _ => (Icons.cloud_sync_outlined, 'Conectando…', c.muted),
    };
    final details = [
      status.pending == 0 ? 'Todo subido' : '${status.pending} por subir',
      if (status.quarantined > 0) '${status.quarantined} con error',
      if (status.lastSyncAt != null) _time(status),
    ].join(' · ');
    return Semantics(
      liveRegion: true,
      child: Row(
        key: const Key('sync-status'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  key: const Key('sync-status-text'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(
                  details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  key: const Key('sync-status-details'),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Hoy basta la hora; si fue otro dia, tambien la fecha.
  static String _time(SyncStatus status) {
    String two(int n) => n.toString().padLeft(2, '0');
    final t = status.lastSyncAt!.toLocal();
    final now = status.now?.toLocal();
    final hour = '${two(t.hour)}:${two(t.minute)}';
    final today =
        now != null &&
        now.year == t.year &&
        now.month == t.month &&
        now.day == t.day;
    return today ? hour : '${two(t.day)}/${two(t.month)} $hour';
  }
}

/// Aviso tranquilo cuando no hay internet: se puede seguir vendiendo. Nunca
/// tapa ni bloquea la venta (RF-018-09).
class ConnectionNotice extends ConsumerWidget {
  const ConnectionNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider);
    final title = switch (status) {
      SyncStatus(outdated: true) =>
        'Actualiza la app para volver a sincronizar.',
      SyncStatus(stale: true) when !status.online =>
        'Más de un día sin sincronizar. Revisa el internet.',
      SyncStatus(outcome: SyncOutcome.offline) =>
        'Sin internet. Sigue vendiendo normal.',
      SyncStatus(outcome: SyncOutcome.error) =>
        'Sin conexión con la nube. Sigue vendiendo normal.',
      _ => null,
    };
    if (title == null) {
      return const SizedBox.shrink();
    }
    final sales = status.pendingSales;
    final body = switch (sales) {
      0 => 'Lo que hagas queda guardado en esta caja.',
      1 => '1 venta guardada en esta caja; se sube sola al volver la conexión.',
      _ =>
        '$sales ventas guardadas en esta caja; se suben solas al volver la '
            'conexión.',
    };
    return StatusNotice(
      key: const Key('connection-notice'),
      icon: _offline(status) ? Icons.cloud_off_outlined : Icons.info_outline,
      title: title,
      body: body,
    );
  }
}

/// Franja amarilla de aviso.
class StatusNotice extends StatelessWidget {
  const StatusNotice({
    required this.title,
    required this.icon,
    this.body,
    this.action,
    super.key,
  });

  final String title;
  final String? body;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return Container(
      width: double.infinity,
      color: c.warnTint,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: c.warnInk),
          const SizedBox(width: 12),
          Expanded(
            child: Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.warnInk,
                  ),
                ),
                if (body != null)
                  Text(body!, style: TextStyle(fontSize: 14, color: c.warnInk)),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
