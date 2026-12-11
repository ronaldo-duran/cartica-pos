import 'dart:async';

import 'package:cartica_pos/src/features/session/sync_loop.dart';
import 'package:cartica_pos/src/features/sync/backoff.dart';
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
    final loop = SyncLoop(() async {
      calls++;
      return true;
    }, every: const Duration(milliseconds: 20))..start();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    loop.stop();
    final seen = calls;
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(seen, greaterThanOrEqualTo(3));
    expect(calls, seen);
  });

  test('si falla reintenta con espera creciente (RF-004-10)', () async {
    final at = <DateTime>[];
    final loop = SyncLoop(
      () async {
        at.add(DateTime.now());
        return false;
      },
      every: const Duration(hours: 1),
      backoff: Backoff(first: const Duration(milliseconds: 20)),
    )..start();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    loop.stop();

    // 0, +20, +40, +80 ms: cuatro vueltas, cada espera mayor que la anterior.
    expect(at.length, inInclusiveRange(3, 5));
    final gaps = [
      for (var i = 1; i < at.length; i++) at[i].difference(at[i - 1]),
    ];
    for (var i = 1; i < gaps.length; i++) {
      expect(gaps[i] > gaps[i - 1], isTrue);
    }
  });

  test('poke adelanta la vuelta y repite si llega durante una', () async {
    var calls = 0;
    final gate = Completer<void>();
    final loop = SyncLoop(() async {
      calls++;
      if (calls == 1) {
        await gate.future;
      }
      return true;
    }, every: const Duration(hours: 1))..start();

    loop.poke();
    expect(calls, 1);
    gate.complete();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(calls, 2);

    loop.poke();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(calls, 3);
    loop.stop();
  });

  test('la espera sube hasta el tope y vuelve a empezar', () {
    final backoff = Backoff();
    final waits = [for (var i = 0; i < 12; i++) backoff.fail()];

    expect(waits.take(4), [
      const Duration(seconds: 1),
      const Duration(seconds: 2),
      const Duration(seconds: 4),
      const Duration(seconds: 8),
    ]);
    expect(waits.last, const Duration(minutes: 5));
    expect(backoff.failures, 12);

    for (var i = 0; i < 40; i++) {
      backoff.fail();
    }
    expect(backoff.fail(), const Duration(minutes: 5));

    backoff.reset();
    expect(backoff.fail(), const Duration(seconds: 1));
  });
}
