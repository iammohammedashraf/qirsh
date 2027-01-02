// The five counts batch 5 converted that a screen still draws, in Arabic, at
// the numbers that make the language change its noun. Each assertion is the
// string the app draws.
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ar = AppLocalizationsAr();

  test('the small counts say the Arabic noun the number asks for', () {
    expect(ar.cardDetail_reconcileBodyFrom(2, _fig(2)), contains('معاملتين'));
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
