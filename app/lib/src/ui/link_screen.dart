import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api/api_errors.dart';
import '../features/session/session_controller.dart';
import 'waiter_screens.dart';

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
      _setError('Sin conexion. Para vincular la caja necesitas internet.');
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
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Cartica POS', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 16),
                if (widget.revoked) ...[
                  Card(
                    color: theme.colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Esta caja fue revocada desde el panel. '
                        'Vinculala otra vez para seguir. '
                        '${widget.pendingEvents} pendientes se conservan.',
                        key: const Key('revoked-message'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'En el panel, abre Cajas y toca "Codigo de vinculacion". '
                  'Escribe aqui el codigo de 8 caracteres.',
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('link-code'),
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Codigo',
                    errorText: _error,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('link-submit'),
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Vinculando...' : 'Vincular caja'),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  key: const Key('waiter-mode'),
                  icon: const Icon(Icons.phone_android),
                  label: const Text('Es el celular de un mesero'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WaiterPairScreen(),
                    ),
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
