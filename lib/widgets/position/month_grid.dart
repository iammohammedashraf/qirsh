// note: The calendar card on the Position screen.
//
// One month, one cell per day, and the grid can move: the arrows take it to the
// months either side, because a calendar that only shows this month cannot
// answer what last month cost or what next month already carries.
//
// A day carries two things. Its colour is what it spent, from `daySpend` - the
// same figure the day sheet prints at the top of its own page - so a day with
// spending and nothing due is no longer blank. Its dots are what falls due on
// it, one per kind of commitment, in the colour the rest of the app uses for
// that kind. Today keeps its own ring and the day whose sheet was last opened
// stays outlined, so the grid answers "what is coming", "what did it cost" and
// "where am I" without a tap and without a guess.
// lib/widgets/position/month_grid.dart
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../providers/forecast.dart';
import '../../theme/app_theme.dart';
import '../../theme/ember.dart';
import '../../utils/calendar_heat.dart';
import '../../utils/numerals.dart';
import '../motion.dart';
import '../../screens/position_sheets.dart';

class PositionMonthGrid extends StatefulWidget {
  const PositionMonthGrid({
    super.key,
    required this.due,
    required this.currency,
  });

  /// Every line the forecast has ahead of him, not only the next 30 days: a
  /// month the arrows reach must carry the same dots as this one.
  final List<ForecastItem> due;
  final String currency;

  @override
  State<PositionMonthGrid> createState() => _PositionMonthGridState();
}

class _PositionMonthGridState extends State<PositionMonthGrid> {
  late DateTime _selected;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = clock.now();
    _selected = DateTime(now.year, now.month, now.day);
    _month = DateTime(now.year, now.month, 1);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// One colour per part of what is due, in the same order as the rows in the
  /// card above the grid: bills, instalments, loans, then money owed to
  /// people. Two lines of the same kind on one day draw one dot, not two.
  ///
  /// A switch expression, not a statement switch with a trailing return: it is
  /// still checked for exhaustiveness at compile time - a seventh source is a
  /// compile error here - and it has no fallback to fall into, so nothing can
  /// draw a colour nobody chose.
  static Color _colorFor(ForecastSource source) => switch (source) {
        ForecastSource.recurring || ForecastSource.card => Ember.warn,
        ForecastSource.installment => Ember.transferSoft,
        ForecastSource.loan => Ember.accent,
        ForecastSource.person => Ember.income,
        ForecastSource.savings || ForecastSource.gam3ya => Ember.ok,
      };

  void _shiftMonth(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final cur = widget.currency;
    final spentByDay = monthSpend(
      app.transactions,
      _month,
      toMain: (t) {
        final acct = app.accountById(t.accountId);
        final txCur =
            t.currency.isNotEmpty ? t.currency : (acct?.currency ?? cur);
        return app.convertToMain(t.amount, txCur);
      },
    );
    final heaviest =
        spentByDay.values.fold<double>(0, (m, v) => v > m ? v : m);
    final monthTotal = spentByDay.values.fold<double>(0, (s, v) => s + v);

    final first = _month;
    final days = DateTime(first.year, first.month + 1, 0).day;
    // The week starts on Saturday here; DateTime.weekday is Mon=1..Sun=7.
    final lead = (first.weekday - 6 + 7) % 7;
    final now = clock.now();
    final thisMonth = DateTime(now.year, now.month, 1);

    return _GridCard(
      child: Column(
        children: [
          Row(
            children: [
              _MonthArrow(
                key: const ValueKey('posMonthPrev'),
                icon: Icons.chevron_left,
                onTap: () => _shiftMonth(-1),
              ),
              const SizedBox(width: 2),
              // The month's name takes the slack, not the figure: with a Spacer
              // between them the total was squeezed against the arrow and, in
              // Arabic, lost its unit off the end of the row.
              Expanded(
                child: Text(
                  Numerals.digits(AppDate('MMMM',
                          Localizations.maybeLocaleOf(context)?.toString())
                      .format(first)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Ember.text),
                ),
              ),
              if (monthTotal > 0.004)
                Text(
                  formatAmount(monthTotal, cur),
                  key: const ValueKey('posMonthSpend'),
                  maxLines: 1,
                  style: const TextStyle(fontSize: 11.5, color: Ember.muted),
                ),
              // A gap, so the arrow reads as the way to the next month rather
              // than as part of the figure beside it.
              const SizedBox(width: 6),
              _MonthArrow(
                key: const ValueKey('posMonthNext'),
                icon: Icons.chevron_right,
                onTap: () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var d = 1; d <= days; d++)
                _cell(context, DateTime(first.year, first.month, d),
                    spentByDay[d] ?? 0, heaviest, thisMonth),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime date, double spent,
      double heaviest, DateTime thisMonth) {
    final colors = <Color>[];
    for (final i in widget.due) {
      // Money coming in is not a commitment: the dots answer what is due.
      if (i.isIncome || !_sameDay(i.date, date)) continue;
      final c = _colorFor(i.source);
      if (!colors.contains(c)) colors.add(c);
    }

    final now = clock.now();
    final isToday = _sameDay(date, now);
    final isSelected = _sameDay(date, _selected);
    final heat = heatOf(spent, heaviest);
    final isThisMonth =
        date.month == thisMonth.month && date.year == thisMonth.year;

    final Color fill;
    if (isSelected) {
      fill = Ember.accent.withValues(alpha: 0.16);
    } else if (heat > 0) {
      fill = Ember.accent.withValues(alpha: 0.06 + 0.30 * heat);
    } else if (isToday) {
      fill = Ember.surfaceAlt;
    } else {
      fill = Colors.transparent;
    }

    return PressLift(
      key: ValueKey('posDay-${date.year}-${date.month}-${date.day}'),
      borderRadius: BorderRadius.circular(10),
      shadowBlur: 8,
      onTap: () {
        setState(() => _selected = date);
        showDaySheet(
            context,
            day: date,
            items: widget.due.where((i) => _sameDay(i.date, date)).toList());
      },
      child: Container(
        key: ValueKey('posDayFill-${date.year}-${date.month}-${date.day}'),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? Ember.accent.withValues(alpha: 0.65)
                : (isToday
                    ? Ember.accent.withValues(alpha: 0.38)
                    : Colors.transparent),
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              Numerals.count(date.day),
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight:
                      isToday || isSelected ? FontWeight.w800 : FontWeight.w500,
                  color: isSelected
                      ? Ember.text
                      : (isToday
                          ? Ember.accentSoft
                          : (isThisMonth
                              ? Ember.muted
                              : Ember.muted.withValues(alpha: 0.55)))),
            ),
            if (colors.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final c in colors.take(4))
                      Container(
                        width: 4,
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration:
                            BoxDecoration(color: c, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The arrow that moves the grid a month. It is a small square rather than an
/// icon button so it cannot grow the card's height on a narrow screen.
class _MonthArrow extends StatelessWidget {
  const _MonthArrow({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressLift(
      borderRadius: BorderRadius.circular(8),
      shadowBlur: 4,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Icon(icon, size: 17, color: Ember.muted),
      ),
    );
  }
}

/// The card the grid sits in. The Position screen's own `_Card` is private to
/// that file, so the widget carries the same shape rather than reaching for it.
class _GridCard extends StatelessWidget {
  const _GridCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: Ember.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Ember.line),
      ),
      child: child,
    );
  }
}
