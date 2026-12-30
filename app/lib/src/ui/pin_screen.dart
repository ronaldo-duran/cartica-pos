import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/pin_authenticator.dart';
import '../features/session/local_store.dart';
import '../features/session/providers.dart';
import '../features/session/session_controller.dart';
import 'widgets/brand_split.dart';
import 'widgets/cartica_scaffold.dart';
import 'widgets/pin_pad.dart';

/// Entrar con PIN, con o sin internet (HU-001-05).
class PinScreen extends ConsumerStatefulWidget {
  const PinScreen({required this.info, super.key});

  final RegisterInfo info;

  @override
  ConsumerState<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends ConsumerState<PinScreen> {
  String? _message;

  Future<bool> _submit(String pin) async {
    final result = await ref.read(pinAuthenticatorProvider).attempt(pin);
    if (!mounted) {
      return false;
    }
    switch (result) {
      case PinAccepted(:final staff):
        ref.read(sessionProvider.notifier).signIn(staff);
        return false;
      case PinRejected(:final attemptsLeft):
        setState(() {
          _message = 'PIN incorrecto. Te quedan $attemptsLeft intentos.';
        });
        return true;
      case PinLocked(:final until):
        final minutes = until.difference(DateTime.now().toUtc()).inMinutes + 1;
        setState(() {
          _message = 'Demasiados intentos. Espera $minutes minutos.';
        });
        return true;
    }
  }

  @override
  Widget build(BuildContext context) => BrandSplit(
    title: widget.info.merchantName,
    subtitle: '${widget.info.registerName} (${widget.info.prefix})',
    footer: const ConnectionBadge(),
    child: PinPad(message: _message, onSubmit: _submit),
  );
}
