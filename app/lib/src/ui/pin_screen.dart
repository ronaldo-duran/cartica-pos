import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/pin_authenticator.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../features/session/session_controller.dart';
import 'sync_status_bar.dart';

/// Entrar con PIN, con o sin internet (HU-001-05).
class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({required this.info, super.key});

  final RegisterInfo info;

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  String _pin = '';
  String? _message;
  bool _busy = false;

  void _press(String digit) {
    if (_busy || _pin.length >= 6) {
      return;
    }
    setState(() {
      _pin += digit;
      _message = null;
    });
  }

  void _backspace() {
    if (_pin.isNotEmpty) {
      setState(() => _pin = _pin.substring(0, _pin.length - 1));
    }
  }

  Future<void> _submit() async {
    if (_pin.length < 4 || _busy) {
      return;
    }
    setState(() => _busy = true);
    final result = await ref.read(pinAuthenticatorProvider).attempt(_pin);
    if (!mounted) {
      return;
    }
    switch (result) {
      case PinAccepted(:final staff):
        ref.read(sessionProvider.notifier).signIn(staff);
      case PinRejected(:final attemptsLeft):
        setState(() {
          _message = 'PIN incorrecto. Te quedan $attemptsLeft intentos.';
          _pin = '';
          _busy = false;
        });
      case PinLocked(:final until):
        final minutes = until.difference(DateTime.now().toUtc()).inMinutes + 1;
        setState(() {
          _message = 'Demasiados intentos. Espera $minutes minutos.';
          _pin = '';
          _busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: SyncStatusBar()),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.info.merchantName, style: theme.textTheme.titleLarge),
              Text(
                '${widget.info.registerName} (${widget.info.prefix})',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              Text(
                List.filled(_pin.length, '●').join(' ').padRight(1),
                key: const Key('pin-dots'),
                style: theme.textTheme.headlineMedium,
              ),
              SizedBox(
                height: 48,
                child: Center(
                  child: Text(
                    _message ?? 'Escribe tu PIN',
                    key: const Key('pin-message'),
                    style: TextStyle(
                      color: _message == null ? null : theme.colorScheme.error,
                    ),
                  ),
                ),
              ),
              _Keypad(
                onDigit: _press,
                onBackspace: _backspace,
                onSubmit: () => unawaited(_submit()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
  });

  final void Function(String) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, VoidCallback onTap, {Key? key}) => Padding(
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        width: 88,
        height: 64,
        child: OutlinedButton(
          key: key,
          onPressed: onTap,
          child: Text(label, style: const TextStyle(fontSize: 24)),
        ),
      ),
    );

    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    return Column(
      children: [
        for (final row in rows)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final d in row) key(d, () => onDigit(d), key: Key('pin-$d')),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            key('⌫', onBackspace, key: const Key('pin-back')),
            key('0', () => onDigit('0'), key: const Key('pin-0')),
            key('OK', onSubmit, key: const Key('pin-ok')),
          ],
        ),
      ],
    );
  }
}
