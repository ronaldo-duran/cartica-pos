import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../money/cop.dart';
import '../theme/cartica_theme.dart';

/// `12500` -> `12.500`, sin el signo pesos.
String groupCop(int pesos) => formatCop(pesos).replaceAll(r'$ ', '');

/// Pone los puntos de miles mientras se escribe. Lo que no sea un numero se
/// deja igual para que la validacion lo explique.
class CopInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final value = parseCop(newValue.text);
    if (value == null || newValue.text.contains(r'$')) {
      return newValue;
    }
    final text = groupCop(value);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Escribe una tecla de [MoneyKeypad] en un campo de dinero.
void typeMoney(TextEditingController field, String digits) {
  final current = parseCop(field.text) ?? 0;
  final next = parseCop('$current$digits');
  if (next != null) {
    field.text = groupCop(next);
  }
}

/// Borra la ultima cifra; si no quedan, deja 0.
void eraseMoney(TextEditingController field) {
  final current = parseCop(field.text) ?? 0;
  field.text = groupCop(current ~/ 10);
}

/// Teclado numerico en pantalla para dinero (RF-018-07). El teclado del PC
/// sigue sirviendo en los mismos campos.
class MoneyKeypad extends StatelessWidget {
  const MoneyKeypad({
    required this.onDigits,
    required this.onErase,
    this.keyHeight = 72,
    this.gap = 10,
    super.key,
  });

  final ValueChanged<String> onDigits;
  final VoidCallback onErase;
  final double keyHeight;
  final double gap;

  @override
  Widget build(BuildContext context) => KeypadGrid(
    keyHeight: keyHeight,
    gap: gap,
    keys: [
      for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '00', '0'])
        KeypadButton(
          key: Key('pad-$d'),
          label: d,
          onPressed: () => onDigits(d),
        ),
      KeypadButton(
        key: const Key('pad-back'),
        label: 'Borrar',
        icon: Icons.backspace_outlined,
        onPressed: onErase,
      ),
    ],
  );
}

/// Doce teclas en tres columnas.
class KeypadGrid extends StatelessWidget {
  const KeypadGrid({
    required this.keys,
    this.keyHeight = 72,
    this.gap = 10,
    super.key,
  });

  final List<Widget> keys;
  final double keyHeight;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var row = 0; row < keys.length; row += 3) ...[
        if (row > 0) SizedBox(height: gap),
        SizedBox(
          height: keyHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = row; i < row + 3; i++) ...[
                if (i > row) SizedBox(width: gap),
                Expanded(child: keys[i]),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

class KeypadButton extends StatelessWidget {
  const KeypadButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    // El foco se queda en el campo que se esta llenando.
    return ExcludeFocus(
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          backgroundColor: primary ? c.brand : c.surface,
          foregroundColor: primary ? c.surface : c.ink,
          side: BorderSide(color: primary ? c.brand : c.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: icon != null
            ? Icon(icon, size: 26, semanticLabel: label)
            : Text(
                label,
                // Las palabras ('Entrar') van mas pequenas que las cifras.
                style: TextStyle(
                  fontSize: label.length > 3 ? 18 : 26,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
