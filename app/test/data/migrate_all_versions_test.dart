import 'package:cartica_pos/src/data/db/database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

/// Cada version publicada de la base local llega a la ultima sin perder lo
/// pendiente (RNF-009-01, CA-009-01). Los esquemas viejos estan en
/// `drift_schemas/`; al subir la version se agrega el nuevo con
/// `dart run drift_dev schema dump`.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  for (var from = 1; from < 7; from++) {
    test('del esquema $from al 7 conserva 20 eventos pendientes', () async {
      final schema = await verifier.schemaAt(from);
      final raw = schema.rawDatabase;
      final columns = from == 1
          ? '(ulid, type, schema_version, payload, created_at)'
          : '(ulid, type, schema_version, payload, created_at, staff_id)';
      for (var i = 0; i < 20; i++) {
        final id = '01JF${i.toString().padLeft(22, '0')}';
        raw.execute(
          'INSERT INTO outbox $columns VALUES '
          "('$id', 'order.paid', 1, '{}', 0${from == 1 ? '' : ", 'S1'"})",
        );
      }
      raw.execute("INSERT INTO settings VALUES ('token_hint', 'x')");

      final db = AppDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 7);

      final rows = await db.select(db.outbox).get();
      expect(rows, hasLength(20));
      expect(rows.every((r) => r.sentAt == null), isTrue);
      expect(await db.readSetting('token_hint'), 'x');
    });
  }
}
