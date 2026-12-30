import 'package:material_ui/material_ui.dart';

import '../theme/cartica_theme.dart';

/// Boton para escoger uno entre varios: salones del plano, categorias de la
/// carta. El escogido va en negro.
class PillButton extends StatelessWidget {
  const PillButton({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.dense = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  /// Para varios en una fila angosta: el texto se encoge antes que cortarse.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 18),
          backgroundColor: selected ? c.ink : c.surface,
          foregroundColor: selected ? c.surface : c.ink,
          side: BorderSide(color: selected ? c.ink : c.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: dense
            ? FittedBox(fit: BoxFit.scaleDown, child: Text(label))
            : Text(label),
      ),
    );
  }
}
