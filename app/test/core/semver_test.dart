import 'package:cartica_pos/src/core/semver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compara versiones por numero', () {
    expect(compareVersions('0.10.0', '0.9.0'), greaterThan(0));
    expect(compareVersions('0.4.0', '0.4.0+7'), 0);
    expect(compareVersions('1.0', '1.0.0'), 0);
    expect(compareVersions('0.3.9', '0.4.0'), lessThan(0));
    expect(compareVersions('x.1.0', '0.1.0'), 0);
  });
}
