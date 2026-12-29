// The two live keys batch 6 converted, in Arabic, at the counts that make the
// language change its noun. Each assertion is the string the app draws.
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:expensy/l10n/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ar = AppLocalizationsAr();
  final en = AppLocalizationsEn();

  test('the imported-transaction count says the Arabic noun it asks for', () {
    expect(ar.backup_importedTransactions(1, _fig(1)), contains('معاملة واحدة'));
    expect(ar.backup_importedTransactions(2, _fig(2)), contains('معاملتين'));
    expect(ar.backup_importedTransactions(3, _fig(3)), contains('٣ معاملات'));
    expect(ar.backup_importedTransactions(11, _fig(11)), contains('١١ معاملة'));
    expect(en.backup_importedTransactions(1, '1'), contains('1 transaction'));
    expect(en.backup_importedTransactions(4, '4'), contains('4 transactions'));
  });

  test('the recurring subtitle count says the Arabic noun it asks for', () {
    expect(ar.recurring_subtitleCount(1, _fig(1)), contains('واحدة'));
    expect(ar.recurring_subtitleCount(2, _fig(2)), contains('اشتراكان'));
    expect(ar.recurring_subtitleCount(3, _fig(3)), contains('٣ اشتراكات'));
    expect(ar.recurring_subtitleCount(11, _fig(11)), contains('١١ اشتراكًا'));
    expect(en.recurring_subtitleCount(1, '1'), contains('1 subscription'));
    expect(en.recurring_subtitleCount(2, '2'), contains('2 subscriptions'));
  });

  test('no Arabic branch carries an Arabic-Indic digit of its own', () {
    for (final n in [0, 1, 2, 3, 11, 100]) {
      expect(ar.backup_importedTransactions(n, ''), isNot(contains('٠')));
      expect(ar.recurring_subtitleCount(n, ''), isNot(contains('٠')));
    }
  });
}

String _fig(int n) {
  const w = '0123456789', a = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => a[w.indexOf(c)]).join();
}
