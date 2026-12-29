// The thirteen count keys 190's note claims in twelve locales. They were in
// English and Arabic only: gen-l10n fills a key a locale lacks from the
// template, so the ten other locales compiled to the English sentence and
// every gate stayed green. This asserts the key exists in every ARB and that
// one of them, German, draws German.
import 'dart:convert';
import 'dart:io';

import 'package:expensy/l10n/app_localizations_de.dart';
import 'package:flutter_test/flutter_test.dart';

const _locales = <String>[
  'en', 'ar', 'de', 'es', 'fr', 'it', 'pt', 'ru', 'bn', 'hi', 'ja', 'zh',
];

const _keys = <String>[
  'outlook_inDays',
  'outlook_next45',
  'bank_cleared',
  'bank_hours',
  'bank_minutes',
  'bank_months',
  'bill_peopleCount',
  'cardDetail_reconcileBodyFrom',
  'gam3ya_monthsLeft',
  'presets_count',
  'settings_periodLast30',
  'settings_trashRetentionDays',
  'version_sheetBehind',
];

void main() {
  test('every locale carries all thirteen count keys', () {
    for (final locale in _locales) {
      final file = File('lib/l10n/app_$locale.arb');
      final arb = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final key in _keys) {
        expect(arb.containsKey(key), isTrue,
            reason: '$locale is missing $key, so it draws the English sentence');
      }
    }
  });

  test('German draws German for them', () {
    final de = AppLocalizationsDe();
    expect(de.bank_hours(1, '1'), '1 Stunde');
    expect(de.bank_hours(3, '3'), '3 Stunden');
    expect(de.bank_minutes(3, '3'), contains('Minuten'));
    expect(de.bank_months(3, '3'), contains('Monate'));
    expect(de.bill_peopleCount(3, '3'), contains('Personen'));
    expect(de.presets_count(3, '3'), contains('Vorlagen'));
    expect(de.settings_trashRetentionDays(3, '3'), contains('Tage'));
    expect(de.version_sheetBehind(3, '3'), contains('Builds'));
    expect(de.bank_cleared(3, '3'), contains('Nachrichten entfernt'));
    expect(de.outlook_inDays(3, '3'), contains('Tagen'));
    expect(de.outlook_next45(3, '3'), contains('Tage'));
    expect(de.gam3ya_monthsLeft(3, '3'), contains('Monate übrig'));
    expect(de.cardDetail_reconcileBodyFrom(3, '3'), contains('Buchungen'));
  });
}
