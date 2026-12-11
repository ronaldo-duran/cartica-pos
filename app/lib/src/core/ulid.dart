import 'dart:math';

/// Generador de ULID (ADR 0002): 48 bits de milisegundos y 80 aleatorios,
/// en base32 de Crockford. Monotono dentro del mismo milisegundo, para que
/// el orden de los eventos de una caja sea el orden en que pasaron.
class UlidGenerator {
  UlidGenerator({Random? random, DateTime Function()? clock})
    : _random = random ?? Random.secure(),
      _clock = clock ?? DateTime.now;

  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  final Random _random;
  final DateTime Function() _clock;
  int _lastTime = -1;
  List<int> _lastRandom = const [];

  String next() {
    final time = _clock().millisecondsSinceEpoch;
    List<int> random;
    if (time == _lastTime) {
      random = _increment(_lastRandom);
    } else {
      random = List<int>.generate(16, (_) => _random.nextInt(32));
    }
    _lastTime = time;
    _lastRandom = random;

    final out = StringBuffer();
    var t = time;
    final timeChars = List<String>.filled(10, '0');
    for (var i = 9; i >= 0; i--) {
      timeChars[i] = _alphabet[t % 32];
      t ~/= 32;
    }
    out.writeAll(timeChars);
    for (final r in random) {
      out.write(_alphabet[r]);
    }
    return out.toString();
  }

  List<int> _increment(List<int> value) {
    final copy = List<int>.of(value);
    for (var i = copy.length - 1; i >= 0; i--) {
      if (copy[i] < 31) {
        copy[i]++;
        return copy;
      }
      copy[i] = 0;
    }
    return copy;
  }
}
