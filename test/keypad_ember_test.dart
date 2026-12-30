// Every form on the entry card draws the card's keypad, and this is what says
// so without a person having to look.
//
// AppNumericKeypad takes `ember`, and told nothing it falls back to the theme's
// colours: the operator column comes out teal and C dark red, next to the
// transaction form's neutral keys. Two forms shipped that way - the gam3ya log
// sheet in 1.22.25.0.194 and the fee sheet long before it - and both were found
// by eye. The next one fails here instead.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every keypad on a card is the card\'s keypad', () {
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.contains('/l10n/'))
        // The widget's own file defines it; the calls live everywhere else.
        .where((f) => !f.path.endsWith('widgets/app_numeric_keypad.dart'))
        .toList();
    expect(sources, isNotEmpty, reason: 'lib has Dart sources to read');

    final missing = <String>[];
    var calls = 0;
    for (final file in sources) {
      final text = file.readAsStringSync();
      // A form on the card is a file that builds one: those are the calls this
      // guards. A keypad on a screen that is not the card may draw whatever
      // that screen draws, and this test does not decide that for it.
      if (!text.contains("entry_card.dart")) continue;
      final pattern = RegExp(r'AppNumericKeypad\(');
      for (final m in pattern.allMatches(text)) {
        calls++;
        // The argument list runs from the opening bracket to its match; a call
        // is written on a handful of lines, so read to the first closing paren
        // that ends the argument list by taking the whole tail and stopping at
        // the next `),` that closes it at column depth. Reading a fixed window
        // is enough here: every call site in the app passes its flags first.
        final tail = text.substring(m.end, (m.end + 400).clamp(0, text.length));
        if (!RegExp(r'ember:\s*true').hasMatch(tail)) {
          final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
          missing.add('${file.path}:$line');
        }
      }
    }

    expect(calls, greaterThan(0), reason: 'the keypad is used somewhere');
    expect(missing, isEmpty,
        reason: 'these calls draw the theme keypad instead of the card\'s: '
            '${missing.join(', ')}');
  });
}
