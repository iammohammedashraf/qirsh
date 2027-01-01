// The pinned day exists in tests only.
//
// The seam is `clock.now()` in the app and `withClock` in the tests. A pin that
// leaked into lib/ would ship a build that thinks it is 20 December 2026, and
// nothing else in the suite would notice, because every test would agree with
// it. This reads the tree and refuses the pin anywhere but test/.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no pinned clock anywhere under lib/', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final banned in const ['withClock', 'Clock.fixed', 'kPinnedToday']) {
        if (source.contains(banned)) {
          offenders.add('${entity.path}: $banned');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'the clock is pinned in tests only; these files pin it in the '
            'app: ${offenders.join(", ")}');
  });
}
