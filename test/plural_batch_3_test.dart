// The four counts batch 3 converted, in Arabic, at the numbers that make the
// language change its noun: none, one, two, a few, many. Each assertion is the
// string the app draws, not the format string it was written from.
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ar = AppLocalizationsAr();

  test('the Insights day counts say the Arabic noun the number asks for', () {
    expect(ar.insights_perDayBasedOn(1, _fig(1)), contains('يوم واحد'));
    expect(ar.insights_perDayBasedOn(2, _fig(2)), contains('يومين'));
    expect(ar.insights_perDayBasedOn(3, _fig(3)), contains('٣ أيام'));
    expect(ar.insights_perDayBasedOn(11, _fig(11)), contains('١١ يومًا'));
    expect(ar.insights_forecastAccuracy(2, _fig(2)), contains('يومين'));
    expect(ar.insights_forecastAccuracy(11, _fig(11)), contains('١١ يومًا'));
  });

  test('the Outlook day counts say the Arabic noun the number asks for', () {
    expect(ar.outlook_inDays(1, _fig(1)), contains('بعد يوم واحد'));
    expect(ar.outlook_inDays(2, _fig(2)), contains('بعد يومين'));
    expect(ar.outlook_inDays(3, _fig(3)), contains('بعد ٣ أيام'));
    expect(ar.outlook_next45(2, _fig(2)), contains('يومين'));
    expect(ar.outlook_next45(11, _fig(11)), contains('١١ يومًا'));
  });
}

String _fig(int n) {
  const w = '0123456789', a = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => a[w.indexOf(c)]).join();
}
