import 'package:material_ui/material_ui.dart';

import '../theme/cartica_theme.dart';
import 'cartica_logo.dart';

/// Una seccion de la navegacion fija.
class ShellSection {
  const ShellSection({
    required this.navKey,
    required this.label,
    required this.icon,
    required this.builder,
  });

  final Key navKey;
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Navegacion fija de la caja (RF-018-02): al costado en pantallas anchas y
/// abajo en las angostas. Las pantallas de adentro se abren sin taparla; en
/// las angostas la barra se esconde mientras hay una abierta, para dejarle
/// el espacio al pedido y al teclado.
class AppShell extends StatefulWidget {
  const AppShell({
    required this.sections,
    required this.personName,
    required this.onSignOut,
    required this.onReturn,
    super.key,
  });

  final List<ShellSection> sections;
  final String personName;
  final VoidCallback onSignOut;

  /// Se llama al volver de una pantalla de adentro y al cambiar de seccion.
  final VoidCallback onReturn;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _navigator = GlobalKey<NavigatorState>();
  final _section = ValueNotifier(0);
  final _depth = ValueNotifier(0);
  late final _observer = _DepthObserver(_depth, () => widget.onReturn());

  @override
  void dispose() {
    _section.dispose();
    _depth.dispose();
    super.dispose();
  }

  void _go(int index) {
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _section.value = index;
    widget.onReturn();
  }

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final wide = isWide(context);
    final content = NavigatorPopHandler(
      onPopWithResult: (_) => _navigator.currentState?.maybePop(),
      child: Navigator(
        key: _navigator,
        observers: [_observer],
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => ValueListenableBuilder(
            valueListenable: _section,
            builder: (context, index, _) =>
                widget.sections[index].builder(context),
          ),
        ),
      ),
    );
    final nav = ValueListenableBuilder(
      valueListenable: _section,
      builder: (context, index, _) => wide
          ? _SideNav(
              sections: widget.sections,
              index: index,
              onTap: _go,
              personName: widget.personName,
              onSignOut: widget.onSignOut,
            )
          : _BottomNav(sections: widget.sections, index: index, onTap: _go),
    );
    final scaffold = Scaffold(
      backgroundColor: c.surface,
      // El teclado del celular lo acomoda la pantalla de adentro.
      resizeToAvoidBottomInset: false,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide) SafeArea(right: false, child: nav),
          Expanded(
            child: KeyedSubtree(key: const ValueKey('content'), child: content),
          ),
        ],
      ),
      bottomNavigationBar: wide || widget.sections.length < 2
          ? null
          : ValueListenableBuilder(
              valueListenable: _depth,
              builder: (context, depth, child) =>
                  depth > 0 ? const SizedBox.shrink() : child!,
              child: SafeArea(top: false, child: nav),
            ),
    );
    // Los avisos salen en este marco: por encima de "Nuevo pedido" en las
    // secciones y de la barra de cobrar en el pedido.
    return ValueListenableBuilder(
      valueListenable: _depth,
      builder: (context, depth, child) => Theme(
        data: toastTheme(context, lift: depth > 0 ? 128 : 76),
        child: child!,
      ),
      child: scaffold,
    );
  }
}

/// Cuantas pantallas hay abiertas encima de la seccion.
class _DepthObserver extends NavigatorObserver {
  _DepthObserver(this.depth, this.onReturn);

  final ValueNotifier<int> depth;
  final VoidCallback onReturn;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) {
      depth.value++;
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _less();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _less();

  void _less() {
    if (depth.value > 0) {
      depth.value--;
      onReturn();
    }
  }
}

class _SideNav extends StatelessWidget {
  const _SideNav({
    required this.sections,
    required this.index,
    required this.onTap,
    required this.personName,
    required this.onSignOut,
  });

  final List<ShellSection> sections;
  final int index;
  final ValueChanged<int> onTap;
  final String personName;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return Container(
      width: 96,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.line)),
      ),
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: CarticaLogo(size: 38),
                  ),
                  const SizedBox(height: 12),
                  for (final (i, s) in sections.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _NavItem(
                        key: s.navKey,
                        icon: s.icon,
                        label: s.label,
                        selected: i == index,
                        tinted: true,
                        onTap: () => onTap(i),
                      ),
                    ),
                  const Spacer(),
                  _NavItem(
                    key: const Key('sign-out'),
                    icon: Icons.logout,
                    label: personName,
                    semanticLabel: 'Salir, $personName',
                    selected: false,
                    tinted: false,
                    onTap: onSignOut,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.sections,
    required this.index,
    required this.onTap,
  });

  final List<ShellSection> sections;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          for (final (i, s) in sections.indexed)
            Expanded(
              child: _NavItem(
                key: s.navKey,
                icon: s.icon,
                label: s.label,
                selected: i == index,
                tinted: false,
                onTap: () => onTap(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.tinted,
    required this.onTap,
    this.semanticLabel,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? semanticLabel;
  final bool selected;
  final bool tinted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final color = selected ? c.brandText : c.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected && tinted ? c.brandTint : c.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: tinted ? 68 : 60,
            width: double.infinity,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: color),
                const SizedBox(height: 4),
                Text(
                  label,
                  semanticsLabel: semanticLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
