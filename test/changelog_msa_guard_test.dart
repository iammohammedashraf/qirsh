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

/// Words that are Egyptian and not MSA, and that MSA does not also use.
///
/// Narrow on purpose. An earlier list also held هو، هي، يعني, and each of
/// those is ordinary MSA, as are فيه meaning "in it", زي a dress, تاني second,
/// فضل remained, بس only, هنا here. A guard carrying them fails correct
/// writing, and a guard that cries wolf is switched off by whoever hits it -
/// then it protects nothing. Only markers that no MSA sentence uses are here.
const List<String> kEgyptian = <String>[
  'اللي',
  'مش',
  'مفيش',
  'مكانش',
  'عشان',
  'كده',
  'كدا',
  'بتاع',
  'بتاعت',
  'بتاعه',
  'حاجة',
  'حاجات',
  'لسه',
  'ديه',
  'دي',
  'ده',
  'دا',
  'دول',
  'النهارده',
  'امبارح',
  'برضه',
  'خلاص',
  'دلوقتي',
  'عايز',
  'عايزة',
  'جوه',
  'جواه',
  'بره',
  'أوي',
  'بقت',
  'بقى',
  'اتعمل',
  'اتعملت',
  'هيتعمل',
  'بالظبط',
];

/// The بـ-prefixed present forms the record's Egyptian uses: بيقول، بتفتح،
/// بيتكتب and their kin.
///
/// A list rather than a pattern, because MSA also starts words with بـ - بين،
/// بناء، بينما، بنفس، بالترتيب - so `^ب[يتن]` fires on correct writing, and an
/// exclusion list would only move the problem to the next such noun. A new
/// verb form is one line here; a false alarm is somebody switching the guard
/// off.
const List<String> kEgyptianPresent = <String>[
  'بيقول',
  'بتقول',
  'بنقول',
  'بيقولوا',
  'بيفتح',
  'بتفتح',
  'بيفضل',
  'بيرسم',
  'بترسم',
  'بيترسم',
  'بيتكتب',
  'بتتكتب',
  'بيتقرأ',
  'بيتقرا',
  'بيتقر',
  'بيقرا',
  'بيبعت',
  'بيوصل',
  'بتوصل',
  'بيعيد',
  'بيكتب',
  'بيكتبه',
  'بيحمل',
  'بيشتغل',
  'بتعرض',
  'بيلف',
  'بيطلب',
  'بيفشل',
  'بتتحسب',
  'بينزل',
  'بيعمل',
  'بيسمي',
  'بيدفع',
  'بتدفع',
  'بياخد',
  'بتاخد',
  'بيجي',
  'بتجي',
  'بيمشي',
  'بيحصل',
  'بتحصل',
];

/// The Egyptian in [lines] between the two indexes, as "entry: «word»".
///
/// Comment blocks are skipped: a round's own short name in Arabic is not copy,
/// and holding it to the record's voice would fail on «مش ائتمان» from a round
/// that shipped a year ago.
///
/// Text inside «» is skipped too. A bullet that names the string it removed -
/// 1.22.11.14.168 lists «مفيش» و«اللي» و«ده» as the words the round took out -
/// is quoting evidence, not writing copy, and a guard cannot tell a quoted old
/// string from new prose without the quotes. The record quotes with «» for
/// exactly that, so what is inside them is left alone.
List<String> scan(List<String> lines, int from, int to) {
  final offenders = <String>[];
  var entry = '(before the first entry)';
  var inComment = false;
  for (var i = from; i < to; i++) {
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
    // the same word, and a guard that misses one spelling is no guard. Quoted
    // spans go first: what sits inside «» is the string being discussed.
    final tokens = line
        .replaceAll(RegExp(r'«[^»]*»'), ' ')
        .replaceAll(RegExp(r'[\u064B-\u0652\u0670]'), '')
        .split(RegExp(r'[^\u0621-\u064A]+'))
        .where((t) => t.isNotEmpty);
    for (final t in tokens) {
      if (kEgyptian.contains(t) || kEgyptianPresent.contains(t)) {
        offenders.add('$entry: «$t»');
        break;
      }
    }
  }
  return offenders;
}

/// Where an entry's heading is in the Arabic half, and where its body ends.
int headingOf(List<String> lines, String version, {required int after}) {
  for (var i = after; i < lines.length; i++) {
    if (lines[i].startsWith('## [$version]')) return i;
  }
  return -1;
}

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
        reason:
            'the Arabic half has no entry for $kFirstMsaEntry, which is the '
            'first one written in MSA; the watermark moved or the entry did');

    final offenders = scan(lines, arStart, watermarkAt);

    expect(offenders, isEmpty,
        reason: 'the Arabic half of the record is MSA from $kFirstMsaEntry up. '
            'These lines carry Egyptian:\n${offenders.join('\n')}');
  });

  test('the marker list still recognises the Egyptian it was built from', () {
    // A guard is only worth its gate if the words it looks for are the words
    // that were actually written. 1.22.29.1.211's Arabic half is real Egyptian
    // that shipped, so the list has to bite on it; if a later tidy-up empties
    // the list, this fails instead of every entry passing for no reason.
    final lines = File('CHANGELOG.md').readAsLinesSync();
    final arStart = lines.indexWhere((l) => l.trim() == '<!-- ar -->');
    final at = headingOf(lines, '1.22.29.1.211', after: arStart);
    expect(at, greaterThan(-1), reason: 'the Arabic half has no 211 entry');
    final next = headingOf(lines, '1.22.29.0.210', after: at);
    expect(next, greaterThan(at), reason: 'the Arabic half has no 210 entry');

    final offenders = scan(lines, at, next);
    expect(offenders, isNotEmpty,
        reason:
            'the 211 entry is Egyptian, so the marker list must flag it; an '
            'empty result means the guard no longer reads what it is given');
  });

  test('a finished MSA entry carrying the words MSA also uses passes', () {
    // The words that made an earlier list cry wolf: فيه meaning "in it", زي a
    // dress, يعني means, تاني second, بس only, هنا here, فضل remained. All are
    // MSA, and an entry built from them has to come through clean - otherwise
    // the guard fails a finished entry and whoever hits it turns the guard off.
    const entry = <String>[
      '## [1.22.29.2.212] - 2027-01-02 · msa',
      '',
      '- **البطاقة تبيّن ما فيه من مبلغ، وزي الحساب في القائمة.** يعني ذلك أن '
          'الرقم تاني مرة يظهر هنا، وفضل كما هو، بس بالاسم الجديد. هنا ينتهي '
          'الأمر.',
    ];
    expect(scan(entry, 0, entry.length), isEmpty,
        reason: 'these lines are MSA; the marker list must not flag them');
  });

  test('a quoted old string is evidence, and the guard leaves it alone', () {
    // 1.22.11.14.168 names the strings its round removed: «مفيش» و«اللي» و«ده».
    // Quoting a word is not writing it, so the bullet passes and the entry
    // needs no exemption list of its own.
    const entry = <String>[
      '## [1.22.11.14.168] - 2026-12-26 · plain-screens',
      '',
      '- **ستة وأربعون نصًا.** خرجت تراكيب «مفيش» و«اللي» و«ده» من هذه الشاشات.',
    ];
    expect(scan(entry, 0, entry.length), isEmpty,
        reason: 'a bullet that quotes a removed string is not colloquial copy');

    const unquoted = <String>[
      '## [1.22.11.14.168] - 2026-12-26 · plain-screens',
      '',
      '- **ستة وأربعون نصًا.** مفيش نص باقٍ على حاله.',
    ];
    expect(scan(unquoted, 0, unquoted.length), isNotEmpty,
        reason: 'the same word outside the quotes is copy, and must bite');
  });

  test('the present-form list still bites on a form the record used', () {
    const entry = <String>[
      '## [1.22.29.1.211] - 2027-01-01 · egyptian',
      '',
      '- **الكرت بيقول الرقم غلط.**',
    ];
    expect(scan(entry, 0, entry.length), isNotEmpty,
        reason: 'بيقول is Egyptian, so the present-form list must flag it');
  });
}
