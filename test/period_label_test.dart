// The period a ledger is showing, in the order an Arabic screen reads it.
//
// It used to be `d/M/yyyy`, which came out as "26/12/01" - the year first - so
// the range on the chip could not be parsed at a glance. A month is named once
// now; a range that crosses months spells both ends.
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:expensy/screens/transactions_screen.dart';

import 'support/frame_locale.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  // One helper sets the language and the digits together, the way the app does
  // at launch: the date formatter reads the language, and a harness that set
  // only the digits drew Arabic digits around an English month.
  setUp(() => useFrameLocale('ar'));
  tearDown(clearFrameLocale);

  test('one month is named once, the day first', () {
    expect(periodLabel(DateTime(2026, 12, 1), DateTime(2026, 12, 31)),
        '١ - ٣١ ديسمبر ٢٠٢٦');
  });

  test('a range across two months spells both ends', () {
    expect(periodLabel(DateTime(2026, 11, 30), DateTime(2026, 12, 31)),
        '٣٠ نوفمبر ٢٠٢٦ - ٣١ ديسمبر ٢٠٢٦');
  });

  test('an open end is an ellipsis, not a day', () {
    expect(periodLabel(null, null), '…');
    expect(periodLabel(DateTime(2026, 12, 1), null), '١ ديسمبر ٢٠٢٦ - …');
    expect(periodLabel(null, DateTime(2026, 12, 31)), '… - ٣١ ديسمبر ٢٠٢٦');
  });

  test('English keeps the same order, in Latin letters', () {
    useFrameLocale('en');
    expect(periodLabel(DateTime(2026, 12, 1), DateTime(2026, 12, 31)),
        '1 - 31 Dec 2026');
  });
}
