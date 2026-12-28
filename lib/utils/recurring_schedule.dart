// What a recurring plan actually costs across a window of time.
//
// A monthly figure that multiplies by twelve is wrong the moment a plan ends:
// an instalment with one payment left is not a year of payments. These walk
// each plan's own due dates instead, so the figure is what is scheduled rather
// than an average of what was.
import '../models/models.dart';

/// Every date [r] falls due between [from] and [to], walking its own frequency
/// from the next payment it owes and stopping at its end date. A plan that has
/// ended falls due on nothing.
List<DateTime> dueDatesIn(RecurringPayment r, DateTime from, DateTime to) {
  if (r.isInstallmentEnded) return const [];
  final step = r.freqVal < 1 ? 1 : r.freqVal;
  final out = <DateTime>[];
  // Each occurrence is counted from the plan's own first date, not from the
  // one before it. Stepping off the previous date carried the day-of-month
  // clamp forward: a plan on the 29th was clamped to the 28th in February and
  // then stayed on the 28th for the rest of its life, which put its thirteenth
  // monthly payment a day inside a twelve-month window and made the yearly
  // figure over-state the commitment by one payment. The clamp belongs to the
  // payment the month cannot hold, not to the series.
  for (var i = 0; i < 700; i++) {
    final date = _occurrence(r.nextDate, r.freqUnit, step, i);
    if (r.endDate != null && date.isAfter(r.endDate!)) break;
    if (date.isAfter(to)) break;
    if (!date.isBefore(from)) out.add(date);
  }
  return out;
}

/// The [i]th occurrence of a plan whose first date is [first], counting from
/// zero, with the day of month clamped only where the month is too short.
DateTime _occurrence(DateTime first, String unit, int step, int i) {
  switch (unit) {
    case 'days':
      return first.add(Duration(days: step * i));
    case 'weeks':
      return first.add(Duration(days: 7 * step * i));
    case 'years':
      return _onDay(first.year + step * i, first.month, first.day, first);
    case 'months':
    default:
      final total = first.month - 1 + step * i;
      return _onDay(first.year + total ~/ 12, total % 12 + 1, first.day, first);
  }
}

/// [y]-[m]-[day], with the day pulled back to the last one the month holds -
/// the 31st in February is the 28th - keeping the time of day the plan carries.
DateTime _onDay(int y, int m, int day, DateTime like) {
  var d = day;
  while (d > 28) {
    final probe = DateTime(y, m, d);
    if (probe.month == m) break;
    d--;
  }
  return DateTime(y, m, d, like.hour, like.minute, like.second);
}

/// What [plans] fall due for between [from] and [to], at the amount each
/// payment carries. An instalment contributes only the payments it has left;
/// a subscription contributes every payment inside the window.
double scheduledTotal(
  Iterable<RecurringPayment> plans,
  DateTime from,
  DateTime to, {
  required double Function(RecurringPayment plan) amountOf,
  bool Function(RecurringPayment plan)? skip,
}) {
  var total = 0.0;
  for (final r in plans) {
    if (skip != null && skip(r)) continue;
    final due = dueDatesIn(r, from, to);
    if (due.isEmpty) continue;
    total += amountOf(r) * due.length;
  }
  return total;
}

/// The first and last instant of the month [day] falls in.
({DateTime from, DateTime to}) monthBounds(DateTime day) => (
      from: DateTime(day.year, day.month, 1),
      to: DateTime(day.year, day.month + 1, 0, 23, 59, 59),
    );

/// The twelve months from [today], which is what a yearly figure means. The
/// window stops the second before the same date next year, so a monthly plan
/// contributes twelve payments and not a thirteenth on the anniversary.
({DateTime from, DateTime to}) yearBounds(DateTime today) => (
      from: DateTime(today.year, today.month, today.day),
      to: DateTime(today.year + 1, today.month, today.day)
          .subtract(const Duration(seconds: 1)),
    );
