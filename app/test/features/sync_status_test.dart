import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/features/sync/sync_service.dart';
import 'package:cartica_pos/src/features/sync/sync_status.dart';
import 'package:cartica_pos/src/ui/widgets/cartica_scaffold.dart';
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
        child: const MaterialApp(
          home: Scaffold(
            body: Column(children: [ConnectionBadge(), ConnectionNotice()]),
          ),
        ),
      ),
    );
    String text(String key) => tester.widget<Text>(find.byKey(Key(key))).data!;
    return '${text('sync-status-text')} · ${text('sync-status-details')}';
  }

  testWidgets('muestra en linea, pendientes y ultima hora (RF-004-07)', (
    tester,
  ) async {
    final text = await barText(tester, SyncOutcome.ok);
    expect(
      text,
      matches(r'^En línea · 2 por subir · 1 con error · (.+ )?\d\d:\d\d$'),
    );
  });

  testWidgets('muestra sin conexion', (tester) async {
    expect(
      await barText(tester, SyncOutcome.offline),
      startsWith('Sin internet'),
    );
    // Tranquiliza y cuenta las ventas, no los eventos (RF-018-09).
    expect(find.text('Sin internet. Sigue vendiendo normal.'), findsOneWidget);
    expect(find.textContaining('Lo que hagas queda guardado'), findsOneWidget);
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
    await barText(
      tester,
      SyncOutcome.offline,
      last: now.subtract(const Duration(days: 2)),
    );
    expect(
      find.textContaining('Más de un día sin sincronizar'),
      findsOneWidget,
    );
  });
}
