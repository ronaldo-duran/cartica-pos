import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/breb/sms_reader.dart';
import '../features/lan/principal_controller.dart';
import '../features/session/local_store.dart';
import '../features/session/session_controller.dart';
import '../features/shift/shift_repository.dart';
import 'breb_screens.dart';
import 'menu_screen.dart';
import 'order_screens.dart';
import 'principal_screen.dart';
import 'shift_screens.dart';
import 'tables_screen.dart';
import 'theme/cartica_theme.dart';
import 'update_banner.dart';
import 'widgets/app_shell.dart';
import 'widgets/cartica_scaffold.dart';

/// La caja con una persona adentro: Mesas, Pedidos, Carta y Turno, segun lo
/// que su rol puede usar (RF-018-02).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({required this.staff, required this.info, super.key});

  final Staff staff;
  final RegisterInfo info;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _timer;

  bool get _cash => canHandleCash(widget.staff.role);

  @override
  void initState() {
    super.initState();
    // Si el dueno la dejo como principal, vuelve a recibir meseros.
    unawaited(ref.read(principalProvider.notifier).restore());
    unawaited(ref.read(smsReaderProvider.notifier).restore());
    // Los meseros abren pedidos y piden cuentas desde el celular, y los
    // minutos corren: Mesas se mantiene al dia sola.
    if (_cash) {
      _timer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => ref.invalidate(openOrdersProvider),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      ref
        ..invalidate(openOrdersProvider)
        ..invalidate(currentShiftProvider)
        ..invalidate(shiftSummaryProvider)
        ..invalidate(paidOrdersProvider);
    }
  }

  void _signOut() => ref.read(sessionProvider.notifier).signOut();

  @override
  Widget build(BuildContext context) {
    final staff = widget.staff;
    WidgetBuilder section(
      String title,
      Widget child, {
      bool needsShift = false,
      String? subtitle,
    }) =>
        (_) => _Section(
          title: title,
          subtitle: subtitle,
          staff: staff,
          info: widget.info,
          onSignOut: _signOut,
          needsShift: needsShift,
          child: child,
        );
    return AppShell(
      personName: staff.name,
      onSignOut: _signOut,
      onReturn: _refresh,
      sections: [
        if (_cash) ...[
          ShellSection(
            navKey: const Key('nav-tables'),
            label: 'Mesas',
            icon: Icons.table_restaurant_outlined,
            builder: section(
              'Mesas',
              TablesView(staff: staff),
              needsShift: true,
            ),
          ),
          ShellSection(
            navKey: const Key('nav-orders'),
            label: 'Pedidos',
            icon: Icons.receipt_long_outlined,
            builder: section(
              'Pedidos',
              OpenOrdersView(staff: staff),
              needsShift: true,
            ),
          ),
        ],
        ShellSection(
          navKey: const Key('open-menu'),
          label: 'Carta',
          icon: Icons.restaurant_menu,
          builder: section(
            'Carta',
            MenuView(staff: staff),
            subtitle: 'Apaga lo que se acabó',
          ),
        ),
        if (_cash)
          ShellSection(
            navKey: const Key('nav-shift'),
            label: 'Turno',
            icon: Icons.schedule,
            builder: section('Turno', ShiftView(staff: staff)),
          ),
      ],
    );
  }
}

/// Marco comun de las secciones: salir, avisos y, si hace falta un turno y no
/// hay, abrirlo ahi mismo.
class _Section extends ConsumerWidget {
  const _Section({
    required this.title,
    required this.staff,
    required this.info,
    required this.onSignOut,
    required this.needsShift,
    required this.child,
    this.subtitle,
  });

  final String title;

  /// Sin uno propio se dice el comercio y la caja.
  final String? subtitle;
  final Staff staff;
  final RegisterInfo info;
  final VoidCallback onSignOut;
  final bool needsShift;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(currentShiftProvider);
    final closed = needsShift && shift.hasValue && shift.value == null;
    return CarticaScaffold(
      title: closed ? 'Abrir turno' : title,
      subtitle: subtitle ?? '${info.merchantName} · ${info.registerName}',
      actions: [
        if (!isWide(context))
          IconButton(
            key: const Key('sign-out'),
            tooltip: 'Salir, ${staff.name}',
            icon: const Icon(Icons.logout),
            onPressed: onSignOut,
          ),
      ],
      banners: [
        const UpdateBanner(),
        PrincipalFailuresBanner(staff: staff),
        const BrebWaitsBanner(),
      ],
      child: switch (shift) {
        _ when !needsShift => child,
        AsyncValue(hasValue: true) =>
          closed ? OpenShiftView(staff: staff) : child,
        AsyncError(:final error) => Center(
          child: Text('No se pudo leer el turno: $error'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}
