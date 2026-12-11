import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/printing/print_service.dart';

/// Corre la impresion aparte (RNF-005-01) y, si falla, avisa con un boton
/// para reintentar (RF-005-08). El pedido ya quedo guardado.
void printInBackground(
  ScaffoldMessengerState messenger,
  Future<List<PrintFailure>> Function() job,
) {
  unawaited(() async {
    final failures = await job();
    report(messenger, failures);
  }());
}

void report(ScaffoldMessengerState messenger, List<PrintFailure> failures) {
  if (failures.isEmpty) {
    return;
  }
  final names = failures.map((f) => f.printer).toSet().join(', ');
  messenger.showSnackBar(
    SnackBar(
      key: const Key('print-failed'),
      duration: const Duration(seconds: 10),
      content: Text('No se pudo imprimir en $names. El pedido quedo guardado.'),
      action: SnackBarAction(
        label: 'Reintentar',
        onPressed: () => printInBackground(messenger, () async {
          final again = <PrintFailure>[];
          for (final f in failures) {
            again.addAll(await f.retry());
          }
          return again;
        }),
      ),
    ),
  );
}
