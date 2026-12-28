// The app's own front door names the repo it is built from.
//
// The settings screen's GitHub tile carried the project's old path, and it
// still opened because GitHub redirects a renamed repo. A redirect is not a
// promise, so the link is checked here against the one constant the updater
// already uses: if the repo ever moves again, one edit moves both.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/services/update_service.dart';

void main() {
  test('the settings GitHub tile points at the repo the app updates from', () {
    final source = File('lib/screens/settings_screen.dart').readAsStringSync();
    // The tile must build its url from the constant, not from a copy of the
    // path: a second copy is what went stale the first time.
    expect(source.contains(r"'https://github.com/$kUpdateRepo'"), isTrue,
        reason: 'the settings tile should open https://github.com/\$kUpdateRepo');
    // The old path must not survive anywhere in the app: it works today only
    // because GitHub redirects it.
    expect(source.contains('Expensy-Personal'), isFalse,
        reason: 'the settings tile still carries the repo\'s old path');
  });

  test('no other screen builds a github url of its own', () {
    final offenders = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final text = f.readAsStringSync();
      for (final line in text.split('\n')) {
        if (line.contains('github.com/') &&
            !line.contains('api.github.com') &&
            !f.path.endsWith('settings_screen.dart')) {
          offenders.add('${f.path}: ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'these lines build a github url outside the settings tile:\n'
            '${offenders.join('\n')}');
  });
}
