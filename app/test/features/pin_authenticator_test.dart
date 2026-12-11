import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/auth/pin_authenticator.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late AppDatabase db;
  late LocalStore store;
  var now = DateTime.utc(2026, 12, 11, 12);

  PinAuthenticator auth() => PinAuthenticator(store, clock: () => now);

  setUp(() async {
    now = DateTime.utc(2026, 12, 11, 12);
    db = memoryDatabase();
    store = LocalStore(db);
    await store.saveBootstrap(
      BootstrapDto.fromJson(
        bootstrapJson(
          staff: [
            {
              'id': 'ana',
              'name': 'Ana',
              'role': 'owner',
              'pin_hash': pinHash('1111'),
              'is_active': true,
            },
            {
              'id': 'caro',
              'name': 'Caro',
              'role': 'cashier',
              'pin_hash': pinHash('3333'),
              'is_active': false,
            },
          ],
        ),
      ),
      now: now,
    );
  });

  tearDown(() => db.close());

  test('reconoce a la persona por su PIN, sin red', () async {
    final result = await auth().attempt('1111');
    expect(result, isA<PinAccepted>());
    expect((result as PinAccepted).staff.name, 'Ana');
    expect(result.staff.isOwner, isTrue);
  });

  test('acepta el bcrypt de PHP (\$2y\$)', () async {
    // Hash hecho por PHP (password_hash), como lo manda la nube.
    await store.saveBootstrap(
      BootstrapDto.fromJson(
        bootstrapJson(
          staff: [
            {
              'id': 'beto',
              'name': 'Beto',
              'role': 'cashier',
              'pin_hash': r'$2y$04$bjClINOleimN7RSvZrwyHenBmv9b.7lc.RO3cVG8nMC2QLKnoxwFq',
              'is_active': true,
            },
          ],
        ),
      ),
      now: now,
    );
    final result = await auth().attempt('1111');
    expect((result as PinAccepted).staff.name, 'Beto');
  });

  test('no deja entrar a una persona inactiva', () async {
    expect(await auth().attempt('3333'), isA<PinRejected>());
  });

  test('bloquea 5 minutos tras 5 errores seguidos (RF-001-11)', () async {
    final a = auth();
    for (var left = 4; left >= 1; left--) {
      final r = await a.attempt('0000');
      expect((r as PinRejected).attemptsLeft, left);
    }
    final locked = await a.attempt('0000');
    expect(locked, isA<PinLocked>());
    expect((locked as PinLocked).until, now.add(const Duration(minutes: 5)));

    // Bloqueada, ni el PIN correcto entra; tampoco al reiniciar la app.
    expect(await auth().attempt('1111'), isA<PinLocked>());

    now = now.add(const Duration(minutes: 5, seconds: 1));
    expect(await auth().attempt('1111'), isA<PinAccepted>());
    expect(await auth().lockedUntil(), isNull);
  });

  test('un acierto reinicia el conteo de errores', () async {
    final a = auth();
    await a.attempt('0000');
    await a.attempt('0000');
    await a.attempt('1111');
    final r = await a.attempt('0000');
    expect((r as PinRejected).attemptsLeft, 4);
  });

  test('un hash dañado no rompe la entrada', () async {
    await store.saveBootstrap(
      BootstrapDto.fromJson(
        bootstrapJson(
          staff: [
            {
              'id': 'x',
              'name': 'X',
              'role': 'cashier',
              'pin_hash': 'no-es-bcrypt',
              'is_active': true,
            },
          ],
        ),
      ),
      now: now,
    );
    expect(await auth().attempt('1111'), isA<PinRejected>());
  });
}
