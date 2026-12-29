// The six account-delete strings, in Arabic, at the numbers that make the
// language change its noun. Each assertion is the string the app draws.
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ar = AppLocalizationsAr();

  test('every account-delete string says the Arabic noun the count asks for', () {
    expect(ar.accounts_blockDeleteRecurring(1, _fig(1)), contains('دفعة متكررة نشطة واحدة'));
    expect(ar.accounts_blockDeleteRecurring(2, _fig(2)), contains('دفعتين متكررتين نشطتين'));
    expect(ar.accounts_blockDeleteRecurring(3, _fig(3)), contains('٣ دفعات متكررة نشطة'));
    expect(ar.accounts_blockDeleteRecurring(11, _fig(11)), contains('١١ دفعة متكررة نشطة'));

    expect(ar.accounts_blockDeleteLoans(2, _fig(2)), contains('قرضين نشطين'));
    expect(ar.accounts_blockDeleteLoans(11, _fig(11)), contains('١١ قرضًا نشطًا'));
    expect(ar.accounts_blockDeleteCertificates(2, _fig(2)), contains('شهادتين نشطتين'));
    expect(ar.accounts_blockDeleteLended(2, _fig(2)), contains('سجلين غير مسوّيين'));
    expect(ar.accounts_blockDeleteSavings(2, _fig(2)), contains('مساهمتين ادخار'));
    expect(ar.accounts_blockDeletePresets(3, _fig(3)), contains('٣ قوالب سريعة'));
  });
}

String _fig(int n) {
  const w = '0123456789', a = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => a[w.indexOf(c)]).join();
}
