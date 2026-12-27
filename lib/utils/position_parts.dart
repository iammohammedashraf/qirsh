// note: The 30-day total on the Position screen, split the way a person reads
// it. Every line lands in exactly one part, so the parts re-partition the total
// instead of changing it. Nothing here computes money: it only adds up lines
// the forecast already made.
// lib/utils/position_parts.dart
import '../providers/forecast.dart';

/// Five sums over one list. [total] is the sum of the parts by construction,
/// so a part can never disagree with the headline above it.
class DueParts {
  const DueParts({
    required this.bills,
    required this.instalments,
    required this.loans,
    required this.owedToPeople,
    required this.savings,
    required this.billsCount,
    required this.instalmentsCount,
    required this.loansCount,
    required this.owedCount,
    required this.savingsCount,
  });

  final double bills;
  final double instalments;
  final double loans;
  final double owedToPeople;
  final double savings;

  final int billsCount;
  final int instalmentsCount;
  final int loansCount;
  final int owedCount;
  final int savingsCount;

  /// What the 30-day headline counts: the four commitments he has to meet.
  /// Savings goals sit in the same window and are shown beside it, but they are
  /// not a commitment, and the total counted them out before this change too,
  /// so the headline figure does not move.
  double get total => bills + instalments + loans + owedToPeople;

  int get count =>
      billsCount + instalmentsCount + loansCount + owedCount + savingsCount;
}

/// Whether a forecast line is one of the commitments a due figure counts.
///
/// The one place that decides it. [partitionDue] totals with it, and the sheet
/// that lists the same lines groups with it, so a figure and the list under it
/// cannot disagree about what is due - which is how the 30-day card came to say
/// 1,000 while the sheet it opened said 3,300, the list counting his salary as
/// something he owed.
///
/// Money coming in is not due: it is money arriving. A savings goal is not due
/// either - a month passing does not make him late on it, which is the whole
/// difference between a bill and an intention. Both are still shown, named, with
/// their own figure; neither is added into what he owes.
///
/// The switch is exhaustive on purpose: a new [ForecastSource] has to say here
/// whether it is due, instead of defaulting into the total.
bool countsAsDue(ForecastItem i) {
  if (i.isIncome) return false;
  return switch (i.source) {
    ForecastSource.recurring ||
    ForecastSource.card ||
    ForecastSource.installment ||
    ForecastSource.loan ||
    ForecastSource.person =>
      true,
    ForecastSource.savings || ForecastSource.gam3ya => false,
  };
}

/// Groups by where each line came from, not by its money kind: a bank loan and
/// money borrowed from a person share a kind but not a part.
DueParts partitionDue(Iterable<ForecastItem> items) {
  var bills = 0.0;
  var instalments = 0.0;
  var loans = 0.0;
  var owed = 0.0;
  var savings = 0.0;
  var billsN = 0;
  var instN = 0;
  var loansN = 0;
  var owedN = 0;
  var savingsN = 0;

  for (final i in items) {
    // Money coming in is not a part of what is due: a salary is a recurring
    // line, but it belongs on the other side of the ledger.
    if (i.isIncome) continue;
    switch (i.source) {
      case ForecastSource.recurring:
      case ForecastSource.card:
        bills += i.amount;
        billsN++;
      case ForecastSource.installment:
        instalments += i.amount;
        instN++;
      case ForecastSource.loan:
        loans += i.amount;
        loansN++;
      case ForecastSource.person:
        owed += i.amount;
        owedN++;
      case ForecastSource.savings:
      case ForecastSource.gam3ya:
        savings += i.amount;
        savingsN++;
    }
  }

  return DueParts(
    bills: bills,
    instalments: instalments,
    loans: loans,
    owedToPeople: owed,
    savings: savings,
    billsCount: billsN,
    instalmentsCount: instN,
    loansCount: loansN,
    owedCount: owedN,
    savingsCount: savingsN,
  );
}
