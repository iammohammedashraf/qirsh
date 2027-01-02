// The record's Arabic half is written in MSA.
//
// He settled MSA for every app string on 28 Dec, and the what's-new card draws
// this record inside the app: builds 210 and 211 went out with Egyptian in
// their Arabic half because whoever wrote those entries wrote them in the voice
// the older archive uses, and nothing in the gate noticed. The archive is being
// converted separately; this guard is about what gets written from now on, so
// the conversion cannot be refilled behind its own back.
//
// It reads CHANGELOG.md, takes the Arabic half (after `<!-- ar -->`), and looks
// only at the entries newer than the first one written in MSA. An entry older
// than that watermark is the archive's business, not this test's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The first entry written in MSA. Everything above it in the Arabic half must
/// be MSA too; everything below it is the archive being converted elsewhere.
const String kFirstMsaEntry = '1.22.29.2.212';

/// Words that are Egyptian and not MSA. Deliberately short: a word that MSA
/// also uses would make the guard fire on correct writing, and a guard that
/// cries wolf is turned off.
const List<String> kEgyptian = <String>[
  'اللي',
  'مش',
  'مفيش',
  'بقت',
  'بقى',
  'عشان',
  'كده',
  'كدا',
  'بتاع',
  'بتاعت',
  'حاجة',
  'حاجات',
  'اتعمل',
  'اتعملت',
  'هيتعمل',
  'خلي',
  'لسه',
  'ديه',
  'دي',
  'هو',
  'هي',
  'النهارده',
  'امبارح',
  'برضه',
  'خلاص',
  'يعني',
];

void main() {
  test('the record writes MSA in its Arabic half, from the watermark up', () {
    final lines = File('CHANGELOG.md').readAsLinesSync();
    final arStart = lines.indexWhere((l) => l.trim() == '<!-- ar -->');
    expect(arStart, greaterThan(-1),
        reason: 'CHANGELOG.md has no `<!-- ar -->` marker');

    // Everything above the watermark's heading, in the Arabic half, is what
    // this build or a later one wrote.
    var watermarkAt = -1;
    for (var i = arStart; i < lines.length; i++) {
      if (lines[i].startsWith('## [$kFirstMsaEntry]')) {
        watermarkAt = i;
        break;
      }
    }
    expect(watermarkAt, greaterThan(-1),
        reason: 'the Arabic half has no entry for $kFirstMsaEntry, which is the '
            'first one written in MSA; the watermark moved or the entry did');

    final offenders = <String>[];
    var entry = '(before the first entry)';
    // The works table and the other comment blocks above the entries are the
    // archive's, not a new entry's: a round's own short name in Arabic is not
    // copy, and holding it to the record's voice would fail on «مش ائتمان»
    // from a round that shipped a year ago.
    var inComment = false;
    for (var i = arStart; i < watermarkAt; i++) {
      final line = lines[i];
      final open = line.indexOf('<!--');
      final close = line.indexOf('-->');
      if (open >= 0 && (close < 0 || close < open)) {
        inComment = true;
        continue;
      }
      if (inComment) {
        if (close >= 0) inComment = false;
        continue;
      }
      if (line.startsWith('## [')) {
        entry = line.replaceFirst('## [', '').split(']').first;
        continue;
      }
      // Diacritics are stripped before the comparison: «يُضبط» and «يضبط» are
      // the same word, and a guard that misses one spelling is no guard.
      final tokens = line
          .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
          .split(RegExp(r'[^\u0621-\u064A]+'))
          .where((t) => t.isNotEmpty);
      for (final t in tokens) {
        if (kEgyptian.contains(t)) {
          offenders.add('$entry: «$t»');
          break;
        }
      }
    }

    expect(offenders, isEmpty,
        reason: 'the Arabic half of the record is MSA from $kFirstMsaEntry up. '
            'These lines carry Egyptian:\n${offenders.join('\n')}');
  });
}
