// test/entry_card_one_accent_test.dart
// One Save accent for every entry form. The card's Save used to take a colour
// from each caller - the expense red, the income teal, the transfer indigo, a
// card's own hue, an account's colour - so the same action was a different
// colour depending on which form he happened to be in.
//
// The check is on the source, not on one screen: a render test can only prove
// the form it draws, and the point is that no form anywhere passes its own hue.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every line in [dir] whose code passes one of [arguments] to a widget.
List<String> offendersUnder(String dir, List<String> arguments) {
  final pattern = RegExp('^\\s*(${arguments.join('|')})\\s*:');
  final out = <String>[];
  for (final entity in Directory(dir).listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i])) {
        out.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
  }
  return out;
}

void main() {
  test('no form passes its own Save colour', () {
    final offenders = offendersUnder('lib', ['saveColor', 'saveLabelColor']);
    expect(
      offenders,
      isEmpty,
      reason: 'an entry form is colouring its own Save:\n${offenders.join('\n')}',
    );
  });

  test('the card keeps one accent for the action', () {
    final card = File('lib/widgets/entry_card.dart').readAsStringSync();
    expect(card.contains('EmberSaveButton'), isTrue,
        reason: 'the card draws the shared Save button');
    // The button owns the colour; the card does not carry one of its own.
    expect(card.contains('final Color saveColor'), isFalse);
    expect(card.contains('final Color saveLabelColor'), isFalse);
  });
}
