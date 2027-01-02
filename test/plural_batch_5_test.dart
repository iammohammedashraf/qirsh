// The counts batch 5 converted that a screen still draws, in Arabic, at the
// numbers that make the language change its noun. Each assertion is the string
// the app draws.
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ar = AppLocalizationsAr();

  test('the small counts say the Arabic noun the number asks for', () {
    expect(ar.bank_cleared(1, _fig(1)), contains('رسالة واحدة'));
    expect(ar.bank_cleared(2, _fig(2)), contains('رسالتان'));
    expect(ar.bank_cleared(11, _fig(11)), contains('١١ رسالة'));
    expect(ar.bank_hours(2, _fig(2)), contains('ساعتان'));
    expect(ar.bank_minutes(3, _fig(3)), contains('٣ دقائق'));
    expect(ar.bank_months(11, _fig(11)), contains('١١ شهرًا'));
    expect(ar.bill_peopleCount(2, _fig(2)), contains('شخصان'));
    expect(ar.cardDetail_reconcileBodyFrom(2, _fig(2)), contains('معاملتين'));
    expect(ar.gam3ya_monthsLeft(2, _fig(2)), contains('شهران'));
    expect(ar.presets_count(2, _fig(2)), contains('قالبان'));
    expect(ar.settings_periodLast30(30, _fig(30)), contains('٣٠ يومًا'));
    expect(ar.settings_trashRetentionDays(7, _fig(7)), contains('٧ أيام'));
    expect(ar.version_sheetBehind(2, _fig(2)), contains('بإصدارين'));
  });
}

String _fig(int n) {
  const w = '0123456789', a = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => a[w.indexOf(c)]).join();
}
