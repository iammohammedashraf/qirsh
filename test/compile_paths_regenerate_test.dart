// test/compile_paths_regenerate_test.dart
//
// Every workflow that compiles the app must regenerate the generated files
// first. Two of them left the tree in one night - the database in #219 and the
// changelog record in D-027 - and both times one workflow that compiles was
// missed: the emulator built the app without writing the record and failed on a
// missing import, so 1.22.21.1.186 could not be device-proven and 1.22.21.1.187
// had to replace it.
//
// A rule that lives in a person's memory gets missed again. This is the rule as
// a check: walk the workflows, find the ones that compile, and fail when any of
// them does not run the generators before it does.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What the build needs, in the order a workflow should run it.
const _generators = <String>[
  'dart run build_runner build',
  'flutter gen-l10n',
  'dart run tool/changelog.dart',
];

/// What counts as compiling the app.
const _builds = <String>[
  'flutter build apk',
  'flutter build appbundle',
  'flutter build aab',
];

/// The jobs in one workflow file, by their key under `jobs:`.
Map<String, String> _jobs(String src) {
  final out = <String, String>{};
  final lines = src.split('\n');
  String? current;
  final buf = StringBuffer();
  for (final line in lines) {
    final m = RegExp(r'^  ([A-Za-z0-9_-]+):\s*$').firstMatch(line);
    if (m != null) {
      if (current != null) out[current] = buf.toString();
      current = m.group(1)!;
      buf.clear();
      continue;
    }
    if (current != null) buf.writeln(line);
  }
  if (current != null) out[current] = buf.toString();
  return out;
}

void main() {
  test('every workflow job that compiles regenerates the generated files first',
      () {
    final offenders = <String>[];
    final dir = Directory('.github/workflows');
    expect(dir.existsSync(), isTrue,
        reason: 'run this test from the repository root');

    for (final f in dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'))) {
      final src = f.readAsStringSync();
      if (!_builds.any(src.contains)) continue;
      for (final entry in _jobs(src).entries) {
        final job = entry.value;
        final buildAt = _builds
            .map(job.indexOf)
            .where((i) => i >= 0)
            .fold<int>(-1, (a, b) => a < 0 ? b : (b < a ? b : a));
        if (buildAt < 0) continue;
        for (final g in _generators) {
          final at = job.indexOf(g);
          if (at < 0) {
            offenders.add('${f.path} job "${entry.key}": never runs "$g"');
          } else if (at > buildAt) {
            offenders.add(
                '${f.path} job "${entry.key}": runs "$g" after it builds');
          }
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'a job that compiles without regenerating first fails on a '
            'fresh checkout the moment a generated file leaves the tree: run '
            'build_runner, gen-l10n and tool/changelog.dart before the first '
            'build command in that job');
  });
}
