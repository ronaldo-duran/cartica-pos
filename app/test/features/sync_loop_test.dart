import 'dart:async';

import 'package:cartica_pos/src/features/session/sync_loop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no encima vueltas y sobrevive a errores', () async {
    var calls = 0;
    final gate = Completer<void>();
    final loop = SyncLoop(() async {
      calls++;
      if (calls == 1) {
        await gate.future;
      }
      throw StateError('nube caida');
    });

    final first = loop.runOnce();
    await loop.runOnce();
    expect(calls, 1);

    gate.complete();
    await first;
    await loop.runOnce();
    expect(calls, 2);
  });

  test('arranca con una vuelta, se repite y se detiene', () async {
    var calls = 0;
    final loop = SyncLoop(
      () async => calls++,
      every: const Duration(milliseconds: 20),
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    loop.stop();
    final seen = calls;
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(seen, greaterThanOrEqualTo(3));
    expect(calls, seen);
  });
}
