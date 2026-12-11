import 'dart:math';

import 'package:cartica_pos/src/core/ulid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tiene 26 caracteres de Crockford y empieza por la hora', () {
    final at = DateTime.utc(2026, 12, 11);
    final id = UlidGenerator(clock: () => at).next();

    expect(id, matches(RegExp(r'^[0-9A-HJKMNP-TV-Z]{26}$')));
    expect(id.substring(0, 10), '01M9H6CJ00');
  });

  test('es monotono en el mismo milisegundo y ordena por tiempo', () {
    var at = DateTime.utc(2026, 12, 11);
    final gen = UlidGenerator(random: Random(1), clock: () => at);
    final ids = [for (var i = 0; i < 50; i++) gen.next()];
    at = at.add(const Duration(milliseconds: 1));
    ids.add(gen.next());

    expect(List.of(ids)..sort(), ids);
    expect(ids.toSet(), hasLength(ids.length));
  });
}
