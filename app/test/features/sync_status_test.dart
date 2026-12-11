import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/features/sync/sync_service.dart';
import 'package:cartica_pos/src/features/sync/sync_status.dart';
import 'package:cartica_pos/src/ui/sync_status_bar.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  final now = DateTime.utc(2026, 12, 11, 15);

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  test('mas de 24 horas sin sincronizar es atrasada (RF-004-08)', () {
    expect(const SyncStatus().stale, isFalse);
    expect(
      SyncStatus(
        lastSyncAt: now.subtract(const Duration(hours: 25)),
        now: now,
      ).stale,
      isTrue,
    );
    expect(
      SyncStatus(
        lastSyncAt: now.subtract(const Duration(hours: 23)),
        now: now,
      ).stale,
      isFalse,
    );
    expect(const SyncStatus(outcome: SyncOutcome.ok).online, isTrue);
    expect(const SyncStatus(outcome: SyncOutcome.outdated).outdated, isTrue);
  });

  Future<ProviderContainer> containerWith(SyncOutcome? outcome) async {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    final recorder = EventRecorder(db, clock: () => now);
    await recorder.record(type: 'x', payload: const {});
    await recorder.record(type: 'x', payload: const {});
    final bad = await recorder.record(type: 'x', payload: const {});
    await (db.update(db.outbox)..where((o) => o.ulid.equals(bad))).write(
      const OutboxCompanion(rejectedReason: Value('unknown_type')),
    );
    await LocalStore(db)
        .setLastSyncAt(now.subtract(const Duration(minutes: 3)));
    await container.read(syncStatusProvider.notifier).reload(outcome);
    return container;
  }

  test('cuenta pendientes y rechazados por separado', () async {
    final container = await containerWith(SyncOutcome.offline);
    final status = container.read(syncStatusProvider);

    expect(status.pending, 2);
    expect(status.quarantined, 1);
    expect(status.online, isFalse);

    await container.read(syncStatusProvider.notifier).reload();
    expect(container.read(syncStatusProvider).outcome, SyncOutcome.offline);
  });

  Future<String> barText(
    WidgetTester tester,
    SyncOutcome? outcome, {
    DateTime? last,
  }) async {
    final container = await tester.runAsync(() async {
      final c = await containerWith(outcome);
      if (last != null) {
        await LocalStore(db).setLastSyncAt(last);
        await c.read(syncStatusProvider.notifier).reload();
      }
      return c;
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container!,
        child: const MaterialApp(home: Scaffold(body: SyncStatusBar())),
      ),
    );
    return tester.widget<Text>(find.byKey(const Key('sync-status-text'))).data!;
  }

  testWidgets('muestra en linea, pendientes y ultima hora (RF-004-07)', (
    tester,
  ) async {
    final text = await barText(tester, SyncOutcome.ok);
    expect(
      text,
      startsWith('En linea · 2 por subir · 1 rechazados · Ultima: '),
    );
  });

  testWidgets('muestra sin conexion', (tester) async {
    expect(
      await barText(tester, SyncOutcome.offline),
      startsWith('Sin conexion'),
    );
  });

  testWidgets('muestra que esta conectando antes de la primera vuelta', (
    tester,
  ) async {
    expect(await barText(tester, null), startsWith('Conectando'));
  });

  testWidgets('pide actualizar la app', (tester) async {
    expect(
      await barText(tester, SyncOutcome.outdated),
      startsWith('Actualiza la app'),
    );
  });

  testWidgets('avisa si lleva mas de un dia sin sincronizar', (tester) async {
    final text = await barText(
      tester,
      SyncOutcome.offline,
      last: now.subtract(const Duration(days: 2)),
    );
    expect(text, startsWith('Mas de un dia sin sincronizar'));
  });
}
