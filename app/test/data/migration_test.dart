import 'package:cartica_pos/src/data/db/database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Una caja instalada con el esquema 1 (spec 001) sube al 2 (spec 002) sin
/// perder lo pendiente.
void main() {
  test('migra del esquema 1 al 2 conservando el outbox', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw
            ..execute(
              'CREATE TABLE outbox (ulid TEXT NOT NULL PRIMARY KEY, '
              'type TEXT NOT NULL, schema_version INTEGER NOT NULL, '
              'payload TEXT NOT NULL, created_at INTEGER NOT NULL, '
              'sent_at INTEGER NULL)',
            )
            ..execute(
              'CREATE TABLE settings (key TEXT NOT NULL PRIMARY KEY, '
              'value TEXT NOT NULL)',
            )
            ..execute(
              "INSERT INTO outbox VALUES ('01A', 'x', 1, '{}', 0, NULL)",
            )
            ..userVersion = 1;
        },
      ),
    );

    final rows = await db.select(db.outbox).get();
    expect(rows.single.ulid, '01A');
    expect(rows.single.staffId, isNull);
    expect(await db.select(db.products).get(), isEmpty);
    await db.close();
  });

  test('migra del esquema 2 al 3 sin perder lo pendiente', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw
            ..execute(
              'CREATE TABLE outbox (ulid TEXT NOT NULL PRIMARY KEY, '
              'type TEXT NOT NULL, schema_version INTEGER NOT NULL, '
              'payload TEXT NOT NULL, created_at INTEGER NOT NULL, '
              'sent_at INTEGER NULL, staff_id TEXT NULL)',
            )
            ..execute(
              'CREATE TABLE settings (key TEXT NOT NULL PRIMARY KEY, '
              'value TEXT NOT NULL)',
            )
            ..execute(
              "INSERT INTO outbox VALUES ('01B', 'x', 1, '{}', 0, NULL, 's')",
            )
            ..userVersion = 2;
        },
      ),
    );

    final row = await db.select(db.outbox).getSingle();
    expect(row.staffId, 's');
    expect(row.rejectedReason, isNull);
    await db.close();
  });
}
