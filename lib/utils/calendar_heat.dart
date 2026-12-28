// note: What a day spent, and how strongly a calendar day carries that colour.
//
// The calendar's colour and the day sheet's headline are one figure read twice:
// [daySpend] is the only place that decides what a day spent, so a day tinted
// dark and the sheet it opens cannot disagree about the day's money. The
// definition is the sheet's own and is not new: an expense counts with the fee
// it carried, a movement between his own accounts is not spending and only its
// fee counts, and money coming in is not spending at all.
// lib/utils/calendar_heat.dart
import 'dart:math' as math;

import '../models/models.dart';
import 'transfer_pairs.dart';

/// The money [day] spent, in the currency [toMain] converts to.
///
/// [all] is every transaction the app holds, not only the day's: a fee is
/// resolved against the payment that carried it and a transfer's two legs are
/// resolved against each other, so both need the wider list.
double daySpend(
  Iterable<AppTransaction> all,
  DateTime day, {
  required double Function(AppTransaction) toMain,
}) {
  final start = DateTime(day.year, day.month, day.day);
  final end = start.add(const Duration(days: 1));
  final everything = all.toList();
  final dayTxs = everything
      .where((t) => !t.date.isBefore(start) && t.date.isBefore(end))
      .toList();
  if (dayTxs.isEmpty) return 0;

  final pairs = pairTransfers(everything);
  final feesByTx = feesByParentTx(everything);
  final allIds = {for (final t in everything) t.id};
  final groupIds = {
    for (final t in everything)
      if ((t.transferGroupId ?? '').isNotEmpty) t.transferGroupId!,
  };

  // A fee belongs inside the payment that carried it, never on a line of its
  // own; a fee whose parent is not loaded stays a row, as it does in the sheet.
  final unfolded = dayTxs
      .where((t) => !feeIsFolded(t, transactionIds: allIds, transferGroupIds: groupIds))
      .toList();

  // A transfer is stored as two legs. When both are on this day it is one
  // movement, drawn once - the outgoing leg - so it is counted once here too.
  final todayIds = {for (final t in unfolded) t.id};
  final seen = <String>{};
  final rows = <AppTransaction>[];
  for (final t in unfolded) {
    final g = t.transferGroupId ?? '';
    final pair = g.isEmpty ? null : pairs[g];
    if (pair != null &&
        todayIds.contains(pair.out.id) &&
        todayIds.contains(pair.inn.id)) {
      if (seen.add(g)) rows.add(pair.out);
      continue;
    }
    rows.add(t);
  }

  double feesOn(AppTransaction t) {
    final own = feesByTx[t.id];
    if (own != null) return feeTotal(own);
    final g = t.transferGroupId ?? '';
    final pair = g.isEmpty ? null : pairs[g];
    return pair?.feeAmount ?? 0;
  }

  var spent = 0.0;
  for (final t in rows) {
    if (t.isTransfer) {
      // Moving his own money is not spending; the fee it cost is.
      spent += feesOn(t);
    } else if (t.type != 'income') {
      spent += toMain(t) + feesOn(t);
    }
  }
  return spent;
}

/// Every day of [month] that spent something, keyed by day of the month.
Map<int, double> monthSpend(
  Iterable<AppTransaction> all,
  DateTime month, {
  required double Function(AppTransaction) toMain,
}) {
  final everything = all.toList();
  final days = DateTime(month.year, month.month + 1, 0).day;
  final out = <int, double>{};
  for (var d = 1; d <= days; d++) {
    final spent =
        daySpend(everything, DateTime(month.year, month.month, d), toMain: toMain);
    if (spent > 0.004) out[d] = spent;
  }
  return out;
}

/// How strongly a day carries its colour, 0 to 1: nothing for a day that spent
/// nothing, 1 for the heaviest day in the month.
///
/// The square root is what makes a light day visible beside a heavy one. On a
/// month whose heaviest day is 2,000, a 200 day is a tenth of it and would read
/// as nothing at all on a linear scale; the root puts it at a third, which is
/// the difference between "he barely spent" and "he did not spend".
double heatOf(double spent, double heaviest) {
  if (spent <= 0 || heaviest <= 0) return 0;
  final frac = (spent / heaviest).clamp(0.0, 1.0);
  return math.sqrt(frac);
}
