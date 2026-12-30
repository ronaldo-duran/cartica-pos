import 'package:material_ui/material_ui.dart';

import '../theme/cartica_theme.dart';
import 'cartica_logo.dart';

/// Pantallas de entrada: la marca a un lado (o arriba, en el celular) y lo
/// que hay que hacer al otro.
class BrandSplit extends StatelessWidget {
  const BrandSplit({
    required this.title,
    required this.child,
    this.subtitle,
    this.footer,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  /// Fijo abajo, como el estado de la conexion.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final wide = isWide(context);
    final logo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CarticaLogo(size: wide ? 48 : 34, color: c.surface),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            'Cartica POS',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: wide ? 22 : 18,
              fontWeight: FontWeight.w700,
              color: c.surface,
            ),
          ),
        ),
      ],
    );
    final names = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: wide ? 48 : 24,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: c.surface,
          ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              subtitle!,
              style: TextStyle(
                fontSize: wide ? 20 : 15,
                fontWeight: FontWeight.w500,
                color: c.surface,
              ),
            ),
          ),
      ],
    );
    final work = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: child,
          ),
        ),
      ),
    );
    final bottom = footer == null
        ? null
        : Padding(padding: const EdgeInsets.all(16), child: footer);
    return Scaffold(
      backgroundColor: wide ? c.sunken : c.brand,
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 2,
                  child: ColoredBox(
                    color: c.brand,
                    child: SafeArea(
                      right: false,
                      child: Padding(
                        padding: const EdgeInsets.all(48),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            logo,
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: names,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: SafeArea(
                    left: false,
                    child: Column(
                      children: [
                        Expanded(child: work),
                        ?bottom,
                      ],
                    ),
                  ),
                ),
              ],
            )
          : SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [logo, names],
                    ),
                  ),
                  Expanded(
                    child: ColoredBox(
                      color: c.sunken,
                      child: Column(
                        children: [
                          Expanded(child: work),
                          ?bottom,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
