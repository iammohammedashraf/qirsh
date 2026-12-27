// test/capture_pairs_test.dart
//
// The walk's own assertion, tested both ways on a machine with no emulator.
//
// In the 162 and 163 runs three captures carried three names and showed one
// picture, with the same md5 across both, and the run passed. The comparison in
// lib/utils/capture_pairs.dart is what stops that coming back; these cases are
// the proof it can fail, since a walk that only ever runs green proves nothing.
import 'package:expensy/utils/capture_pairs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pairs = [
    ['01_launch', '02_home_with_data'],
    ['02_home_with_data', '03_after_restore'],
  ];

  test('two different pictures are no problem', () {
    final shots = {
      '01_launch': [1, 2, 3],
      '02_home_with_data': [4, 5, 6],
      '03_after_restore': [7, 8, 9],
    };
    expect(capturePairProblems(shots, pairs), isEmpty);
  });

  test('the restore capture being the home capture again is a failure', () {
    final shots = {
      '01_launch': [1, 2, 3],
      '02_home_with_data': [4, 5, 6],
      '03_after_restore': [4, 5, 6],
    };
    final problems = capturePairProblems(shots, pairs);
    expect(problems, hasLength(1));
    expect(problems.single, contains('02_home_with_data and 03_after_restore'));
    expect(problems.single, contains('the same picture'));
  });

  test('a capture that was never taken is a failure, not a skip', () {
    final shots = {
      '01_launch': [1, 2, 3],
      '02_home_with_data': [4, 5, 6],
    };
    final problems = capturePairProblems(shots, pairs);
    expect(problems, hasLength(1));
    expect(problems.single, contains('03_after_restore.png was never captured'));
  });
}
