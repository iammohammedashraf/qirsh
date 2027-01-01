// test/check_strings_dead_keys_test.dart
//
// The strings check refused every removal, which is right for a translation round
// and wrong for the dead keys - strings no screen reads, left behind by screens
// that were replaced. The rule now: an addition still fails, a removal passes only
// when this diff proves the key is dead, and a removal of a key a screen still
// reads fails and names it.
//
// The check is a python script over two git revisions, so this test builds a
// throwaway repository and runs it there.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _arb(Map<String, String> strings) {
  final keys = strings.keys.toList()..sort();
  return '{\n${keys.map((k) => '  ${'"'}$k${'"'}: ${'"'}${strings[k]}${'"'}').join(',\n')}\n}\n';
}

void main() {
  late Directory root;
  late String script;

  String git(List<String> args) {
    final r = Process.runSync('git', args, workingDirectory: root.path);
    if (r.exitCode != 0) {
      throw StateError('git ${args.join(' ')} failed: ${r.stderr}');
    }
    return (r.stdout as String).trim();
  }

  void write(String path, String body) {
    final f = File('${root.path}/$path');
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(body);
  }

  String check(String base, String head) {
    final r = Process.runSync('python3', [script, base, head],
        workingDirectory: root.path);
    return '${r.stdout}${r.stderr}'.trim();
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('strings_check');
    script = '${Directory.current.path}/tool/check_strings.py';
    git(['init', '-q']);
    git(['config', 'user.email', 'test@example.com']);
    git(['config', 'user.name', 'test']);
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('a dead key may be removed, and the check says so', () {
    write('lib/l10n/app_en.arb', _arb({'live_key': 'Live', 'dead_key': 'Dead'}));
    write('lib/l10n/app_ar.arb', _arb({'live_key': 'حي', 'dead_key': 'ميت'}));
    write('lib/screen.dart', "const a = l10n.live_key;\n");
    git(['add', '.']);
    git(['commit', '-qm', 'base']);
    final base = git(['rev-parse', 'HEAD']);

    write('lib/l10n/app_en.arb', _arb({'live_key': 'Live'}));
    write('lib/l10n/app_ar.arb', _arb({'live_key': 'حي'}));
    git(['add', '.']);
    git(['commit', '-qm', 'dead key removed']);

    final out = check(base, 'HEAD');
    expect(out, contains('REMOVED 1 dead key(s)'));
    expect(out, isNot(contains('FAILED')));
  });

  test('a key the source still reads may not be removed', () {
    write('lib/l10n/app_en.arb', _arb({'live_key': 'Live'}));
    write('lib/l10n/app_ar.arb', _arb({'live_key': 'حي'}));
    write('lib/screen.dart', "const a = l10n.live_key;\n");
    git(['add', '.']);
    git(['commit', '-qm', 'base']);
    final base = git(['rev-parse', 'HEAD']);

    write('lib/l10n/app_en.arb', _arb({'other_key': 'Other'}));
    write('lib/l10n/app_ar.arb', _arb({'other_key': 'آخر'}));
    git(['add', '.']);
    git(['commit', '-qm', 'removed a live key and added one']);

    final out = check(base, 'HEAD');
    expect(out, contains('FAILED'));
  });

  test('an addition still fails', () {
    write('lib/l10n/app_en.arb', _arb({'live_key': 'Live'}));
    write('lib/l10n/app_ar.arb', _arb({'live_key': 'حي'}));
    write('lib/screen.dart', "const a = l10n.live_key;\n");
    git(['add', '.']);
    git(['commit', '-qm', 'base']);
    final base = git(['rev-parse', 'HEAD']);

    write('lib/l10n/app_en.arb', _arb({'live_key': 'Live', 'new_key': 'New'}));
    write('lib/l10n/app_ar.arb', _arb({'live_key': 'حي', 'new_key': 'جديد'}));
    git(['add', '.']);
    git(['commit', '-qm', 'added a key']);

    final out = check(base, 'HEAD');
    expect(out, contains('FAILED'));
    expect(out, contains('keys added'));
  });
}
