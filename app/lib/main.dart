import 'package:drift/drift.dart' show TableUpdateQuery, UpdateKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'src/data/db/open.dart';
import 'src/features/session/providers.dart';
import 'src/features/session/session_controller.dart';
import 'src/features/session/sync_loop.dart';
import 'src/features/sync/sync_status.dart';
import 'src/ui/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final db = openAppDatabase();
  final container = ProviderContainer(
    overrides: [databaseProvider.overrideWithValue(db)],
  );
  final loop = SyncLoop(() async {
    final session = await container.read(sessionProvider.future);
    // Sin vincular o en el celular del mesero no hay nada que subir.
    if (session is NeedsLink || session is WaiterPaired) {
      return true;
    }
    return container.read(sessionProvider.notifier).refresh();
  })..start();

  // Cada evento nuevo sale para la nube de una vez (spec 004).
  db
      .tableUpdates(
        TableUpdateQuery.onTable(db.outbox, limitUpdateKind: UpdateKind.insert),
      )
      .listen((_) {
        loop.poke();
        container.read(syncStatusProvider.notifier).reload();
      });

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CarticaPosApp(),
    ),
  );
}
