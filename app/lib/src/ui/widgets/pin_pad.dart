import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/cartica_theme.dart';
import 'keypad.dart';

/// Teclado para entrar con PIN, en la caja y en el celular del mesero.
class PinPad extends StatefulWidget {
  const PinPad({required this.onSubmit, this.message, super.key});

  /// Devuelve true si hay que volver a escribirlo.
  final Future<bool> Function(String pin) onSubmit;

  /// Por que no entro, si ya se intento.
  final String? message;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  bool _busy = false;
  bool _typing = false;

  void _press(String digit) {
    if (_busy || _pin.length >= 6) {
      return;
    }
    setState(() {
      _pin += digit;
      _typing = true;
    });
  }

  void _backspace() {
    if (!_busy && _pin.isNotEmpty) {
      setState(() => _pin = _pin.substring(0, _pin.length - 1));
    }
  }

  Future<void> _submit() async {
    if (_pin.length < 4 || _busy) {
      return;
    }
    setState(() => _busy = true);
    var clear = false;
    try {
      clear = await widget.onSubmit(_pin);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _typing = false;
          _pin = clear ? '' : _pin;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    final message = _typing ? null : widget.message;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message ?? 'Escribe tu PIN',
              key: const Key('pin-message'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: message == null ? 24 : 17,
                fontWeight: FontWeight.w700,
                color: message == null ? c.ink : c.brandText,
              ),
            ),
            // Solo lo que se ha escrito: no se dice cuantos digitos tiene.
            Semantics(
              label: '${_pin.length} dígitos escritos',
              child: SizedBox(
                key: const Key('pin-dots'),
                height: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 14,
                  children: [
                    for (var i = 0; i < _pin.length; i++)
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: c.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            KeypadGrid(
              keyHeight: isWide(context) ? 72 : 60,
              keys: [
                for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                  KeypadButton(
                    key: Key('pin-$d'),
                    label: d,
                    onPressed: () => _press(d),
                  ),
                KeypadButton(
                  key: const Key('pin-ok'),
                  label: 'Entrar',
                  primary: true,
                  onPressed: () => unawaited(_submit()),
                ),
                KeypadButton(
                  key: const Key('pin-0'),
                  label: '0',
                  onPressed: () => _press('0'),
                ),
                KeypadButton(
                  key: const Key('pin-back'),
                  label: 'Borrar',
                  icon: Icons.backspace_outlined,
                  onPressed: _backspace,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Cada persona entra con el suyo.',
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}
