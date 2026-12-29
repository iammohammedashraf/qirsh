// A report, not a check: which Arabic nouns carry two different dual endings.
//
// Arabic has two dual endings and they are not interchangeable. ـان is the nominative
// (بطاقتان، رصيدهما) and ـين is the oblique, used as an object or after a preposition
// (مرتبط بـ بطاقتين، خلال يومين). Both are correct in the right sentence, so a stem that
// carries both is not by itself a defect: it is a place where someone has to read the two
// sentences and see whether they sit in the same grammatical slot.
//
// What this finds is the class of mistake that is invisible in review: the same slot worded
// two ways. accounts_cardsBalanceExcluded said «بطاقتين، …» while its sibling key said
// «بطاقتان، رصيدهما», and both render into the same Text two lines apart.
//
// It prints the table and exits 0 whatever it finds. Nothing gates on this and nothing should:
// a check that flagged all four stems it currently finds would be wrong three times out of
// four, and a check that is wrong most of the time teaches everyone to ignore it.
//
// Pure dart:io. No packages, no network.
import 'dart:convert';
import 'dart:io';

const String kArb = 'lib/l10n/app_ar.arb';

/// The dual endings and what they are, in the order they are matched: the feminine pair
/// first, because ـتان ends in ان and ـتين ends in ين.
const Map<String, String> kEndings = <String, String>{
  'تان': 'nominative',
  'تين': 'oblique',
  'ان': 'nominative',
  'ين': 'oblique',
};

/// Arabic letters only: the ARB carries no diacritics, and a token split on anything else
/// would break «بـ» and the punctuation that follows a word.
final RegExp kArabicWord = RegExp(r'[\u0621-\u064A]+');

class Occurrence {
  Occurrence(this.key, this.word, this.ending, this.role, this.sentence);

  final String key;
  final String word;
  final String ending;
  final String role;
  final String sentence;
}

void main(List<String> args) {
  final File file = File(kArb);
  if (!file.existsSync()) {
    stderr.writeln('$kArb not found. Run this from the repository root.');
    exit(0);
  }

  final Map<String, dynamic> arb =
      jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

  // stem -> ending -> occurrences
  final Map<String, Map<String, List<Occurrence>>> byStem =
      <String, Map<String, List<Occurrence>>>{};
  int tokens = 0;
  int duals = 0;

  for (final MapEntry<String, dynamic> entry in arb.entries) {
    final String key = entry.key;
    final dynamic value = entry.value;
    if (value is! String) continue;
    for (final RegExpMatch match in kArabicWord.allMatches(value)) {
      final String word = match.group(0)!;
      tokens++;
      String? ending;
      for (final String candidate in kEndings.keys) {
        if (word.endsWith(candidate) && word.length > candidate.length + 1) {
          ending = candidate;
          break;
        }
      }
      if (ending == null) continue;
      duals++;
      String stem = word.substring(0, word.length - ending.length);
      // The definite article does not change which noun this is: «الحسابين» belongs with
      // «حسابين».
      if (stem.startsWith('ال') && stem.length > 3) {
        stem = stem.substring(2);
      }
      byStem
          .putIfAbsent(stem, () => <String, List<Occurrence>>{})
          .putIfAbsent(ending, () => <Occurrence>[])
          .add(Occurrence(key, word, ending, kEndings[ending]!, value));
    }
  }

  final List<String> both = byStem.keys
      .where((String stem) => byStem[stem]!.length > 1)
      .toList()
    ..sort((String a, String b) => byStem[b]!
        .values
        .fold<int>(0, (int n, List<Occurrence> o) => n + o.length)
        .compareTo(byStem[a]!
            .values
            .fold<int>(0, (int n, List<Occurrence> o) => n + o.length)));

  stdout.writeln('Arabic dual endings across $kArb');
  stdout.writeln('');
  stdout.writeln('  $tokens Arabic words, $duals with a dual ending, '
      '${byStem.length} stems, ${both.length} stems carrying both endings.');
  stdout.writeln('');

  if (both.isEmpty) {
    stdout.writeln('No stem carries both endings.');
    exit(0);
  }

  for (final String stem in both) {
    final Map<String, List<Occurrence>> forms = byStem[stem]!;
    stdout.writeln('  $stem');
    for (final String ending in forms.keys) {
      final List<Occurrence> found = forms[ending]!;
      stdout.writeln('    -$ending (${kEndings[ending]}) x${found.length}');
      for (final Occurrence o in found) {
        stdout.writeln('        ${o.word}  ·  ${o.key}');
      }
    }
    stdout.writeln('');
  }

  stdout.writeln('How to read this: ـان and ـتان are the nominative, ـين and ـتين the oblique.');
  stdout.writeln('A stem with both is only a defect when both sit in the same grammatical slot -');
  stdout.writeln('the same line of the same screen, worded two ways. Everything else here is');
  stdout.writeln('Arabic doing what it does.');
  exit(0);
}
