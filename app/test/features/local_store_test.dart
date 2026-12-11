import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late LocalStore store;
  final now = DateTime.utc(2026, 12, 11, 15, 29, 58);

  setUp(() {
    db = memoryDatabase();
    store = LocalStore(db);
  });

  tearDown(() => db.close());

  test('arranca sin vincular', () async {
    expect(await store.linkState(), LinkState.unlinked);
    expect(await store.registerInfo(), isNull);
  });

  test('guarda el comercio, la caja, las personas y el desfase', () async {
    await store.saveBootstrap(BootstrapDto.fromJson(bootstrapJson()), now: now);

    final info = await store.registerInfo();
    expect(info?.merchantName, 'Asadero de ejemplo');
    expect(info?.prefix, 'C1');
    expect((await store.activeStaff()).single.name, 'Ana');
    expect(await store.clockOffset(), const Duration(seconds: 2));
  });

  test('saca a las personas inactivas y a las que ya no vienen', () async {
    await store.saveBootstrap(
      BootstrapDto.fromJson(
        bootstrapJson(
          staff: [
            for (final (id, active) in [('a', true), ('b', true)])
              {
                'id': id,
                'name': id,
                'role': 'cashier',
                'pin_hash': 'x',
                'is_active': active,
              },
          ],
        ),
      ),
      now: now,
    );
    await store.saveBootstrap(
      BootstrapDto.fromJson(
        bootstrapJson(
          staff: [
            {
              'id': 'a',
              'name': 'a',
              'role': 'cashier',
              'pin_hash': 'x',
              'is_active': false,
            },
          ],
        ),
      ),
      now: now,
    );

    expect(await store.activeStaff(), isEmpty);
  });

  test('cambia de comercio sin mezclar personas', () async {
    await store.saveBootstrap(BootstrapDto.fromJson(bootstrapJson()), now: now);
    await store.saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson(merchantId: 'otro', staff: [])),
      now: now,
    );

    expect(await store.activeStaff(), isEmpty);
  });

  test('cuenta los eventos pendientes', () async {
    await db
        .into(db.outbox)
        .insert(
          OutboxCompanion.insert(
            ulid: '01A',
            type: 'sale.created',
            schemaVersion: 1,
            payload: '{}',
            createdAt: now,
          ),
        );

    expect(await store.pendingEvents(), 1);
  });

  test('guarda el estado de la vinculacion', () async {
    await store.setLinkState(LinkState.revoked);
    expect(await store.linkState(), LinkState.revoked);
  });
}
