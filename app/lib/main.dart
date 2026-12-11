import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'src/data/db/open.dart';
import 'src/features/session/providers.dart';
import 'src/features/session/session_controller.dart';
import 'src/features/session/sync_loop.dart';
import 'src/ui/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: [databaseProvider.overrideWithValue(openAppDatabase())],
  );
  SyncLoop(() async {
    final session = await container.read(sessionProvider.future);
    if (session is! NeedsLink) {
      await container.read(sessionProvider.notifier).refresh();
    }
  }).start();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CarticaPosApp(),
    ),
  );
}
