import 'dart:io';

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

  test(
    'migra del esquema 5 al 7 agregando efectivo, cuenta y equipos',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final dir = await Directory.systemTemp.createTemp('pos');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/caja.db');
      final fresh = AppDatabase(NativeDatabase(file));
      await fresh.select(fresh.orders).get();
      await fresh.close();

      final db = AppDatabase(
        NativeDatabase(
          file,
          setup: (raw) {
            if (raw.userVersion == 8) {
              raw
                ..execute('ALTER TABLE orders DROP COLUMN cash_tendered')
                ..execute('ALTER TABLE orders DROP COLUMN bill_requested_at')
                ..execute('DROP TABLE paired_devices')
                ..execute('ALTER TABLE payments DROP COLUMN confirmation')
                ..execute('ALTER TABLE payments DROP COLUMN sms_sender')
                ..execute('ALTER TABLE payments DROP COLUMN sms_received_at')
                ..execute('ALTER TABLE payments DROP COLUMN sms_reference')
                ..execute(
                  'INSERT INTO orders (id, number, sequence, kind, status, '
                  'created_by, created_at) VALUES '
                  "('O1', 'C1-0001', 1, 'counter', 'paid', 'S0', 0)",
                )
                ..userVersion = 5;
            }
          },
        ),
      );
      final row = await db.select(db.orders).getSingle();
      expect(row.number, 'C1-0001');
      expect(row.cashTendered, isNull);
      expect(row.billRequestedAt, isNull);
      expect(await db.select(db.pairedDevices).get(), isEmpty);
      await db.close();
    },
  );
}
