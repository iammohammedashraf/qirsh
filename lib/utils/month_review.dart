// lib/utils/month_review.dart
//
// The four things the centre of Analysis answers, worked out once and passed to
// the screen: where this month stands against last, what a day costs on
// average, the single biggest expense, and where the month is heading.
//
// Pure: the caller supplies the month and "now", so nothing here reads a clock
// and a test can ask about any month.
import '../models/models.dart';
import '../providers/aggregations.dart';

/// One month's answer, with the month before it for comparison.
class MonthReview {
  const MonthReview({
    required this.month,
    required this.thisMonth,
    required this.lastMonth,
    required this.elapsedDays,
    required this.daysInMonth,
    required this.biggestExpense,
    required this.projectedExpense,
    required this.projectionIsPace,
  });

  final DateTime month;
  final PeriodTotals thisMonth;
  final PeriodTotals lastMonth;

  /// Days of this month that have happened, from its first to [now]. A month
  /// that has not started is zero; a finished month is its full length.
  final int elapsedDays;
  final int daysInMonth;

  /// The largest single expense of the month, or null when it spent nothing.
  final AppTransaction? biggestExpense;

  /// Where the month lands if the rest of it spends like the days so far. For a
  /// month already over it is the month's own expense, not a projection.
  final double projectedExpense;

  /// Whether [projectedExpense] is a pace rather than the month's own figure.
  /// The card says which, because "you will spend" and "you spent" are not the
  /// same sentence.
  final bool projectionIsPace;

  /// What a day of this month has cost so far.
  double get dailyAverage =>
      elapsedDays == 0 ? 0 : thisMonth.expense / elapsedDays;

  /// This month's expense against last month's, in money. Positive means this
  /// month has spent more.
  double get expenseChange => thisMonth.expense - lastMonth.expense;

  /// The same change as a share of last month, or null when last month spent
  /// nothing: a share of zero is not a number, it is a division by it.
  double? get expenseChangeRatio => lastMonth.expense == 0
      ? null
      : expenseChange / lastMonth.expense;

  /// Nothing was recorded this month.
  bool get isEmpty => thisMonth.count == 0;

  /// The month has run its course, so its figure is a fact rather than a pace.
  bool get monthIsOver => elapsedDays == daysInMonth;

  /// The fewest days a pace may be drawn from. One day of spending multiplied
  /// by a month is not a forecast, it is that day repeated - and a block that
  /// shouts 77,500 from a single day is the one thing on the screen nobody
  /// would believe.
  static const int minPaceDays = 3;

  /// Whether a pace means anything yet.
  bool get paceIsMeaningful => projectionIsPace && elapsedDays >= minPaceDays;
}

/// The review for [month] (any day inside it) from [transactions], as of [now].
///
/// [accountId] narrows every figure to one account, the way the month tab's
/// filter does.
MonthReview monthReview({
  required List<AppTransaction> transactions,
  required DateTime month,
  required DateTime now,
  String? accountId,
  CurrencyConverter? convert,
  TransactionCurrencyResolver? resolveCurrency,
}) {
  final first = DateTime(month.year, month.month, 1);
  final next = DateTime(month.year, month.month + 1, 1);
  final last = DateTime(month.year, month.month - 1, 1);
  final daysInMonth = next.subtract(const Duration(days: 1)).day;

  // How much of this month has happened. A month in the past is whole, a month
  // in the future has not begun, and the current one runs to today.
  final today = DateTime(now.year, now.month, now.day);
  int elapsed;
  if (today.isBefore(first)) {
    elapsed = 0;
  } else if (!today.isBefore(next)) {
    elapsed = daysInMonth;
  } else {
    elapsed = today.day;
  }

  PeriodTotals totalsFor(DateTime start, DateTime end) =>
      FinancialAggregations.periodTotals(
        transactions,
        start: start,
        end: end,
        accountId: accountId,
        convert: convert,
        resolveCurrency: resolveCurrency,
      );

  final thisMonth = totalsFor(first, next);
  final lastMonth = totalsFor(last, first);

  AppTransaction? biggest;
  double biggestAmount = 0;
  for (final t in transactions) {
    if (FinancialAggregations.isExcludedFromTotals(t)) continue;
    if (t.date.isBefore(first) || !t.date.isBefore(next)) continue;
    if (accountId != null &&
        t.accountId != accountId &&
        t.paidViaAccountId != accountId) {
      continue;
    }
    if (t.type != 'expense') continue;
    final amount = t.amount.abs();
    if (amount > biggestAmount) {
      biggestAmount = amount;
      biggest = t;
    }
  }

  final projectionIsPace = elapsed > 0 && elapsed < daysInMonth;
  final projected = projectionIsPace
      ? thisMonth.expense / elapsed * daysInMonth
      : thisMonth.expense;

  return MonthReview(
    month: first,
    thisMonth: thisMonth,
    lastMonth: lastMonth,
    elapsedDays: elapsed,
    daysInMonth: daysInMonth,
    biggestExpense: biggest,
    projectedExpense: projected,
    projectionIsPace: projectionIsPace,
  );
}
