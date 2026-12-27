// lib/utils/capture_pairs.dart
//
// What the device walk's captures have to prove, as a function rather than a
// loop inside the test.
//
// Three captures - a launch, a home screen with data, a screen after a restore
// - carried three names while the files showed one picture, in both the 162 and
// 163 runs, with the same md5 across both. An assertion that compares them is
// the only thing that stops that coming back, and it belongs here so it can be
// tested both ways on a machine with no emulator: this function is what the walk
// fails on, and `test/capture_pairs_test.dart` proves it goes red when two
// captures are identical and when one was never taken.
import 'package:flutter/foundation.dart';

/// The problems with a set of captures: a pair whose two captures came back
/// byte-identical, or a capture that was never taken at all.
///
/// Empty means every pair shows two different states, which is what the walk
/// holds. A missing capture is a problem and not a skip: skipping it let a run
/// go green with four pictures instead of five and said nothing about which
/// state was never photographed.
List<String> capturePairProblems(
    Map<String, List<int>> shots, List<List<String>> pairs) {
  final problems = <String>[];
  for (final pair in pairs) {
    final a = shots[pair[0]];
    final b = shots[pair[1]];
    final missing = a == null ? pair[0] : (b == null ? pair[1] : null);
    if (missing != null) {
      problems.add('$missing.png was never captured, so the pair '
          '${pair[0]}/${pair[1]} cannot be compared: the state that file names '
          'was never photographed');
      continue;
    }
    if (listEquals(a, b)) {
      problems.add('${pair[0]} and ${pair[1]} are the same picture: the '
          'capture is not showing the state its name claims');
    }
  }
  return problems;
}
