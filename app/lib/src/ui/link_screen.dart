import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/api_errors.dart';
import '../features/session/session_controller.dart';
import 'theme/cartica_theme.dart';
import 'waiter_screens.dart';
import 'widgets/brand_split.dart';
import 'widgets/form_body.dart';

/// Vincular la caja con el codigo del panel (HU-001-04). Tambien es la
/// pantalla de la caja revocada (CA-001-04).
class LinkScreen extends ConsumerStatefulWidget {
  const LinkScreen({required this.revoked, this.pendingEvents = 0, super.key});

  final bool revoked;
  final int pendingEvents;

  @override
  ConsumerState<LinkScreen> createState() => _LinkScreenState();
}

class _LinkScreenState extends ConsumerState<LinkScreen> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).link(_code.text);
    } on ApiValidation catch (e) {
      _setError(e.errors['code']?.first ?? e.message);
    } on ApiOffline {
      _setError('Sin conexión. Para vincular la caja necesitas internet.');
    } on ApiException catch (e) {
      _setError(e.message);
    }
  }

  void _setError(String message) {
    if (mounted) {
      setState(() {
        _busy = false;
        _error = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = CarticaColors.of(context);
    return BrandSplit(
      title: 'Conecta esta caja',
      subtitle: 'Se hace una sola vez',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (widget.revoked)
            Panel(
              child: Text(
                'Esta caja fue revocada desde el panel. '
                'Vincúlala otra vez para seguir. '
                '${widget.pendingEvents} pendientes se conservan.',
                key: const Key('revoked-message'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: c.brandText,
                ),
              ),
            ),
          Text(
            'En el panel, abre Cajas y toca "Código de vinculación". '
            'Escribe aquí el código de 8 caracteres.',
            style: TextStyle(fontSize: 16, color: c.ink),
          ),
          TextField(
            key: const Key('link-code'),
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
            ),
            decoration: InputDecoration(labelText: 'Código', errorText: _error),
            onSubmitted: (_) => _submit(),
          ),
          FilledButton(
            key: const Key('link-submit'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 60)),
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Vinculando...' : 'Vincular caja'),
          ),
          OutlinedButton.icon(
            key: const Key('waiter-mode'),
            icon: const Icon(Icons.phone_android),
            label: const Text('Es el celular de un mesero'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WaiterPairScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
