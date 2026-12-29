// test/account_name_language_guard_test.dart
//
// A screen that draws an account's name must say which language it draws it in.
// The helper used to default that to English, and three call sites took the
// default: the account card in the deck, and the card page's title and name
// row. On an Arabic app those three drew the English name for an account that
// carried both, which is 1.22.21.1.186.
//
// The default is gone now - `languageCode` is required, so the compiler catches
// the next one at the call site. This test catches the case the compiler cannot
// see: a call that passes a literal or a variable that is not the language on
// screen, and any future helper that grows the same trap.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The text of the call whose name starts at [start], parentheses balanced.
String _call(String src, int start) {
  var i = src.indexOf('(', start);
  if (i < 0) return '';
  var depth = 0;
  for (var j = i; j < src.length; j++) {
    if (src[j] == '(') depth++;
    if (src[j] == ')') {
      depth--;
      if (depth == 0) return src.substring(start, j + 1);
    }
  }
  return src.substring(start);
}

void main() {
  test('every accountDisplayName call says which language it draws', () {
    final offenders = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      var at = 0;
      while (true) {
        final i = src.indexOf('accountDisplayName(', at);
        if (i < 0) break;
        at = i + 1;
        // The definition, not a call.
        if (src.substring(0, i).trimRight().endsWith('String')) continue;
        final call = _call(src, i);
        if (!call.contains('languageCode:')) {
          final line = '\n'.allMatches(src.substring(0, i)).length + 1;
          offenders.add('${f.path}:$line');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'an account name drawn without the language on screen reads '
            'English on an Arabic app: pass '
            "languageCode: Localizations.localeOf(context).languageCode");
  });

  test('the helper has no default language to fall back to', () {
    final src = File('lib/utils/account_names.dart').readAsStringSync();
    expect(src.contains("{required String languageCode}"), isTrue,
        reason: 'a default of en is how three screens came to draw English '
            'names on an Arabic app');
    expect(src.contains("String languageCode = 'en'"), isFalse);
  });
}
