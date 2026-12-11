import 'package:drift/drift.dart';

part 'database.g.dart';

/// El comercio de esta caja. Una sola fila.
class Merchants extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get timezone => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Copia local de las personas de la caja, con el hash del PIN para entrar
/// sin internet (RF-001-10).
class StaffMembers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get role => text()();
  TextColumn get pinHash => text()();
  BoolColumn get isActive => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Esta caja. Una sola fila.
class Registers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get prefix => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Eventos por enviar a la nube (ADR 0002). Base de la spec 004: nunca se
/// borran al revocar la caja (RF-001-12).
class Outbox extends Table {
  TextColumn get ulid => text()();
  TextColumn get type => text()();
  IntColumn get schemaVersion => integer()();
  TextColumn get payload => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get sentAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {ulid};
}

/// Valores sueltos: estado de la vinculacion, bloqueo por PIN, desfase del
/// reloj.
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(tables: [Merchants, StaffMembers, Registers, Outbox, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<String?> readSetting(String key) async {
    final row = await (select(
      settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> writeSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<void> deleteSetting(String key) =>
      (delete(settings)..where((s) => s.key.equals(key))).go();
}
