import 'package:clock/clock.dart';

/// Whole calendar days from today to [date].
///
/// Both ends are cut to their date before subtracting, so a plan due tomorrow
/// reads 1 at one minute past midnight and at one minute to midnight alike.
/// Two separate subtractions are how the list and the detail page came to
/// disagree about the same plan: the list cut both sides to dates and the
/// detail page subtracted the raw clock, which swallowed the hours already
/// spent today. The dates are then counted in UTC, so a daylight-saving change
/// between the two dates cannot turn a 90-day plan into 89.
int calendarDaysUntil(DateTime date, {DateTime? now}) {
  final from = _dateOnly(now ?? clock.now());
  final to = _dateOnly(date);
  return to.difference(from).inDays;
}

DateTime _dateOnly(DateTime t) => DateTime.utc(t.year, t.month, t.day);
