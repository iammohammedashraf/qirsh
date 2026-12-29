// The two counts on Wrapped's habit slide, in Arabic, at the numbers that make
// Arabic change its noun: none, one, two, a few, many. A count drawn as a bare
// figure with a fixed noun reads as a translation of the English sentence, and
// this screen's sibling string already carried the plural set - these two did
// not.
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ar = AppLocalizationsAr();

  test('the habit sentence says the Arabic noun the count asks for', () {
    String text(int n) => ar.wrapped_heroHabitDesc(n, _figures(n));
    expect(text(0), 'لم تُسجّل أي يوم بدون إنفاق.');
    expect(text(1), contains('يوماً واحداً'));
    expect(text(2), contains('يومين'));
    expect(text(3), contains('٣ أيام'));
    expect(text(11), contains('١١ يوماً'));
  });

  test('the "of N days" line says the Arabic noun the count asks for', () {
    String text(int n) => ar.wrapped_zeroSpendOfDays(n, _figures(n));
    expect(text(0), contains('صفر يوم'));
    expect(text(1), contains('يوم واحد'));
    expect(text(2), contains('يومين'));
    expect(text(3), contains('٣ أيام'));
    expect(text(11), contains('١١ يوماً'));
  });
}

/// The figure as the app draws it: Arabic-Indic digits, so the sentence is
/// read as it appears rather than as the format string writes it.
String _figures(int n) {
  const western = '0123456789';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => arabic[western.indexOf(c)]).join();
}
