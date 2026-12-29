import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The archive is being rewritten to Modern Standard Arabic one entry at a
/// time, so the invariant that makes a single entry's rewrite safe is stated
/// here as a test: the Arabic half of the record carries every version the
/// English half carries, in the same order, with the same number of lines
/// under it. A batch that drops a bullet, a version or a kind fails here, and
/// the failure names the version rather than the file.
///
/// The parser refuses the same three things and the gate runs it, so this is
/// not the only guard; it is the one that says why the guard exists.
void main() {
  /// Version -> number of bullets under it, in file order.
  Map<String, int> shape(String block) {
    final out = <String, int>{};
    String? current;
    for (final line in block.split('\n')) {
      final head = RegExp(r'^## \[([0-9.]+)\]').firstMatch(line);
      if (head != null) {
        final version = head.group(1)!;
        current = version;
        out[version] = 0;
      } else if (line.startsWith('- ') && current != null) {
        out[current] = (out[current] ?? 0) + 1;
      }
    }
    return out;
  }

  test('the committed record pairs every version across both halves', () {
    final text = File('CHANGELOG.md').readAsStringSync();
    final halves = text.split('<!-- ar -->');
    expect(halves.length, 2, reason: 'one Arabic marker, not zero or two');

    final en = shape(halves[0]);
    final ar = shape(halves[1]);
    expect(en, isNotEmpty);
    expect(ar.keys.toList(), en.keys.toList(),
        reason: 'the Arabic half carries every version, in the same order');
    for (final version in en.keys) {
      expect(ar[version], en[version],
          reason: '$version carries the same number of lines in both halves');
    }
  });
}
