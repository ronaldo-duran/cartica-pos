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

  /// Quien lo hizo (desde la version 2 del esquema).
  TextColumn get staffId => text().nullable()();

  /// Si la nube lo rechazo, por que. Queda en cuarentena y no se reintenta
  /// (RF-004-06; desde la version 3 del esquema).
  TextColumn get rejectedReason => text().nullable()();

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

/// Estacion de destino de la comanda (spec 002).
class Stations extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Producto. El precio es entero en pesos (RNF-002-02).
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text()();
  TextColumn get stationId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  IntColumn get price => integer()();
  IntColumn get position => integer()();
  BoolColumn get isSoldOut => boolean()();
  DateTimeColumn get soldOutChangedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ModifierGroups extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get minChoices => integer()();
  IntColumn get maxChoices => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ModifierOptions extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get name => text()();
  IntColumn get price => integer()();
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ProductModifierGroups extends Table {
  TextColumn get productId => text()();
  TextColumn get groupId => text()();
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {productId, groupId};
}

/// Agotados marcados en esta caja que la carta de la nube aun no refleja
/// (RF-002-09). Gana el cambio mas reciente.
class SoldOutOverrides extends Table {
  TextColumn get productId => text()();
  BoolColumn get isSoldOut => boolean()();
  DateTimeColumn get changedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {productId};
}

/// Turno de la caja (spec 006). Uno abierto a la vez por caja.
class Shifts extends Table {
  TextColumn get id => text()();
  TextColumn get openedBy => text()();
  DateTimeColumn get openedAt => dateTime()();
  IntColumn get openingCash => integer()();
  TextColumn get closedBy => text().nullable()();
  DateTimeColumn get closedAt => dateTime().nullable()();

  /// Lo contado al cerrar, por medio de pago, en JSON.
  TextColumn get counted => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Entrada o salida de efectivo con motivo (RF-006-03). Nunca se edita.
class CashMovements extends Table {
  TextColumn get id => text()();
  TextColumn get shiftId => text()();
  TextColumn get direction => text()();
  IntColumn get amount => integer()();
  TextColumn get reason => text()();
  TextColumn get staffId => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Pedido (spec 003). Su estado sale de sus eventos: abierto, cobrado o
/// anulado.
class Orders extends Table {
  TextColumn get id => text()();
  TextColumn get number => text()();
  IntColumn get sequence => integer()();

  /// Turno al que pertenece; null si se paso al siguiente turno y aun no
  /// abre (RF-006-08).
  TextColumn get shiftId => text().nullable()();
  TextColumn get kind => text()();
  TextColumn get tableLabel => text().nullable()();
  TextColumn get customerName => text().nullable()();
  TextColumn get customerPhone => text().nullable()();
  TextColumn get customerAddress => text().nullable()();
  IntColumn get deliveryFee => integer().withDefault(const Constant(0))();
  IntColumn get discount => integer().withDefault(const Constant(0))();
  TextColumn get discountReason => text().nullable()();
  TextColumn get status => text()();
  TextColumn get createdBy => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get paidAt => dateTime().nullable()();
  TextColumn get voidReason => text().nullable()();

  /// Efectivo que entrego el cliente, para reimprimir el ticket (spec 005;
  /// desde la version 6 del esquema).
  IntColumn get cashTendered => integer().nullable()();

  /// Cuenta pedida por el mesero o la caja (RF-012-05; desde la version 7).
  DateTimeColumn get billRequestedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Item del pedido con nombre y precio del momento (spec 003).
class OrderItems extends Table {
  TextColumn get id => text()();
  TextColumn get orderId => text()();

  /// Tanda: cada envio a cocina es una comanda aparte (RF-003-05).
  IntColumn get batch => integer()();
  TextColumn get productId => text()();
  TextColumn get name => text()();
  IntColumn get unitPrice => integer()();
  IntColumn get quantity => integer()();

  /// Adicionales elegidos en JSON.
  TextColumn get modifiers => text()();
  TextColumn get note => text().nullable()();
  TextColumn get stationId => text().nullable()();
  DateTimeColumn get sentAt => dateTime().nullable()();
  DateTimeColumn get removedAt => dateTime().nullable()();
  TextColumn get removedReason => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Pago de un pedido. El efectivo se guarda ya sin vueltas (RF-006-07).
class Payments extends Table {
  TextColumn get id => text()();
  TextColumn get orderId => text()();
  TextColumn get shiftId => text()();
  TextColumn get method => text()();
  IntColumn get amount => integer()();
  DateTimeColumn get createdAt => dateTime()();

  /// Bre-B: `sms` o `manual`, y del SMS solo remitente, hora y los ultimos
  /// 4 de la referencia (RNF-014-01; desde la version 8).
  TextColumn get confirmation => text().nullable()();
  TextColumn get smsSender => text().nullable()();
  DateTimeColumn get smsReceivedAt => dateTime().nullable()();
  TextColumn get smsReference => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Celular emparejado con esta caja principal (RF-011-02; desde la version
/// 7). La llave se guarda con SHA-256, nunca en claro.
class PairedDevices extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get keyHash => text()();
  TextColumn get pairedBy => text()();
  DateTimeColumn get pairedAt => dateTime()();
  DateTimeColumn get lastSeenAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Merchants,
    StaffMembers,
    Registers,
    Outbox,
    Settings,
    Stations,
    Categories,
    Products,
    ModifierGroups,
    ModifierOptions,
    ProductModifierGroups,
    SoldOutOverrides,
    Shifts,
    CashMovements,
    Orders,
    OrderItems,
    Payments,
    PairedDevices,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(outbox, outbox.staffId);
        for (final TableInfo<Table, Object?> table in [
          stations,
          categories,
          products,
          modifierGroups,
          modifierOptions,
          productModifierGroups,
          soldOutOverrides,
        ]) {
          await m.createTable(table);
        }
      }
      if (from < 3) {
        await m.addColumn(outbox, outbox.rejectedReason);
      }
      if (from < 4) {
        await m.createTable(shifts);
        await m.createTable(cashMovements);
      }
      if (from < 5) {
        await m.createTable(orders);
        await m.createTable(orderItems);
        await m.createTable(payments);
      }
      if (from == 5) {
        await m.addColumn(orders, orders.cashTendered);
      }
      if (from >= 5 && from < 7) {
        await m.addColumn(orders, orders.billRequestedAt);
      }
      if (from < 7) {
        await m.createTable(pairedDevices);
      }
      if (from >= 5 && from < 8) {
        await m.addColumn(payments, payments.confirmation);
        await m.addColumn(payments, payments.smsSender);
        await m.addColumn(payments, payments.smsReceivedAt);
        await m.addColumn(payments, payments.smsReference);
      }
    },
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
