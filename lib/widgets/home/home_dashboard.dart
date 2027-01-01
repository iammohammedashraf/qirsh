// lib/widgets/home/home_dashboard.dart
// note: Customisable Home dashboard. The layout is a list of 'id:size' tokens
// saved in settings.homeLayout (so it travels with backups). Sizes: s = half
// width, m = full width, l = full width with extra detail. Hidden widgets are
// simply absent from the list and can be added back from the gallery.
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../../providers/aggregations.dart';
import '../../providers/app_provider.dart';
import '../../screens/accounts_screen.dart';
import '../../screens/budget_screen.dart';
import '../../screens/card_instalments_screen.dart';
import '../../screens/debts_loans_screen.dart';
import '../../screens/gam3ya_screen.dart';
import '../../screens/loan_detail_screen.dart';
import '../../screens/position_screen.dart';
import '../../screens/recurring_detail_screen.dart';
import '../../screens/recurring_screen.dart';
import '../../screens/wishlist_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/ember.dart';
import '../../theme/glass.dart';
import '../../utils/haptics.dart';
import '../presets_carousel.dart';
import 'accounts_overview.dart';
import 'net_worth_card.dart';
import 'safe_to_spend_card.dart';
import '../motion.dart';
import '../../utils/numerals.dart';
import '../reminders_audit_card.dart';

enum HomeSize { s, m, l }

extension HomeSizeLabel on HomeSize {
  String get token => name;

  /// The size's name in the app's language, from the record like every other
  /// word on this screen. It used to be an English literal pushed through the
  /// dashboard's substitution table.
  String label(AppLocalizations l10n) => this == HomeSize.s
      ? l10n.settings_textSizeSmall
      : this == HomeSize.m
          ? l10n.settings_textSizeMedium
          : l10n.settings_textSizeLarge;
}

class HomeLayoutEntry {
  final String id;
  final HomeSize size;
  const HomeLayoutEntry(this.id, this.size);
  String get token => '$id:${size.token}';
}

typedef _Builder = Widget Function(BuildContext, HomeSize);

class _Spec {
  final String id;
  final String title;
  final IconData icon;
  final List<HomeSize> sizes;
  final HomeSize defaultSize;
  final _Builder builder;
  const _Spec(this.id, this.title, this.icon, this.sizes, this.defaultSize,
      this.builder);
}

const _fullOnly = [HomeSize.l];
const _allSizes = [HomeSize.s, HomeSize.m, HomeSize.l];

double _monthlyOf(RecurringPayment r) {
  final v = r.freqVal < 1 ? 1 : r.freqVal;
  switch (r.freqUnit) {
    case 'days':
      return r.amount * 30 / v;
    case 'weeks':
      return r.amount * 52 / 12 / v;
    case 'years':
      return r.amount / 12 / v;
    default:
      return r.amount / v;
  }
}

/// A tile's date, with a door to the plan it belongs to when that date has
/// already passed. Nothing is late, nothing to tap: the line is then plain
/// text and the only target on the card is the module behind it.
_TileWhen _whenFor<T>(BuildContext context, DateTime date,
    Widget Function(T item) screen, T item) {
  final now = clock.now();
  final today = DateTime(now.year, now.month, now.day);
  final late = DateTime(date.year, date.month, date.day).isBefore(today);
  return _TileWhen(date,
      late: late, open: late ? () => _open(context, screen(item)) : null);
}

void _open(BuildContext context, Widget screen) {
  AppHaptics.tap(context, HapticStrength.light);
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

/// The data a tile shows. [lines] only appear at the large size.
/// The date a module tile carries: when the next thing falls due, whether it
/// has already fallen, and the door to it when it has. The door exists only
/// when something is behind, so the marked line is always the late one.
class _TileWhen {
  final DateTime date;
  final bool late;
  final VoidCallback? open;
  const _TileWhen(this.date, {this.late = false, this.open});
}

/// The Budgets tile's value when there is no budget set. The one tile whose
/// value is a word rather than a figure, so it goes through the same translator
/// as its subtitle: before this it printed the Latin "None" on an Arabic Home
/// while every card around it read «لا شيء».
String budgetsEmptyValue(BuildContext c) =>
    AppLocalizations.of(c)!.shared_widgets_none;

class _TileData {
  final String value;
  final String subtitle;
  final List<String> lines;
  final Color? valueColor;
  final _TileWhen? when;
  /// Set by the tile helper when [value] is a plain money total, so it can
  /// count up.
  final double? number;
  final String Function(double)? formatter;
  const _TileData(this.value, this.subtitle,
      {this.lines = const [],
      this.valueColor,
      this.number,
      this.formatter,
      this.when});
}

/// One budget as the Home tile reads it: the same pacing the Budgets card
/// reads, kept together so the tile's figure and its percentage come from one
/// pass over one budget.
class _BudgetTileRow {
  const _BudgetTileRow({
    required this.name,
    required this.used,
    required this.spendable,
    required this.committed,
  });

  final String name;
  final double used;
  final double spendable;
  final double committed;
}

class _DataTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final HomeSize size;
  final _TileData data0;
  final VoidCallback onTap;
  const _DataTile(
      {required this.icon,
      required this.title,
      required this.size,
      required _TileData data,
      required this.onTap})
      : data0 = data;

  @override
  Widget build(BuildContext context) {
    final muted = Ember.muted;
    final title = this.title;
    final data = _TileData(data0.value, data0.subtitle,
        lines: data0.lines,
        valueColor: data0.valueColor,
        number: data0.number,
        formatter: data0.formatter,
        when: data0.when);
    // The date, and a mark that says it leads somewhere. Without the mark it is
    // plain text with no target, so the only thing to tap on the card is the
    // module behind it.
    Widget whenLine(_TileWhen w) {
      final text = Text(
        w.late ? '${AppDate('d MMM').format(w.date)} · ${AppLocalizations.of(context)!.recurring_overdue}' : AppDate('d MMM').format(w.date),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: w.late ? Ember.accent : Ember.muted),
      );
      final row = Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: text),
        if (w.open != null) ...[
          const SizedBox(width: 3),
          Icon(Icons.arrow_outward_rounded,
              size: 12, color: w.late ? Ember.accent : Ember.muted),
        ],
      ]);
      if (w.open == null) return row;
      return InkWell(
        key: const Key('tileWhenDoor'),
        onTap: w.open,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2), child: row),
      );
    }

    final titleRow = Row(children: [
      Icon(icon, size: 15, color: Ember.accent),
      const SizedBox(width: 6),
      Expanded(
        child: Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Ember.muted)),
      ),
    ]);
    Widget valueText(TextStyle st, {int? maxLines}) => data.number != null
        ? CountUpText(value: data.number!, format: data.formatter!, style: st)
        : Text(data.value,
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            style: st);
    final valueStyle = TextStyle(
        fontSize: size == HomeSize.l ? 22 : 16,
        fontWeight: FontWeight.w900,
        color: data.valueColor);
    Widget body;
    if (size == HomeSize.m) {
      body = Row(children: [
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleRow,
                const SizedBox(height: 6),
                // Two facts share this line ("owed to you · you owe"), so it
                // wraps to a second line rather than cutting the second one
                // off on a 360pt screen.
                Text(data.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: muted)),
                if (data.when != null) ...[
                  const SizedBox(height: 3),
                  whenLine(data.when!),
                ],
              ]),
        ),
        const SizedBox(width: 10),
        valueText(valueStyle),
      ]);
    } else {
      body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            titleRow,
            const SizedBox(height: 8),
            valueText(valueStyle, maxLines: 1),
            const SizedBox(height: 2),
            Text(data.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: muted)),
            if (data.when != null) ...[
              const SizedBox(height: 2),
              whenLine(data.when!),
            ],
            if (size == HomeSize.l && data.lines.isNotEmpty) ...[
              const SizedBox(height: 10),
              Divider(
                  height: 1, color: Ember.line),
              const SizedBox(height: 8),
              for (final l in data.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(l,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Ember.muted)),
                ),
            ],
          ]);
    }
    return PressLift(
        child: Material(
      color: Ember.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border:
                Border.all(color: Ember.line),
          ),
          child: body,
        ),
      ),
    ));
  }
}

/// A widget spec's title, in the language on screen.
///
/// The specs are a const list, so they carry the record's key rather than a
/// word; the key is what the gallery, the tile header and the tests agree on,
/// and the word is read where it is drawn.
String _specTitle(AppLocalizations l10n, String key) => switch (key) {
      'position_netWorth' => l10n.position_netWorth,
      'pacing_dailyBudget' => l10n.pacing_dailyBudget,
      'accountsOverview_title' => l10n.accountsOverview_title,
      'home_debtsLoans' => l10n.home_debtsLoans,
      'card_instalments' => l10n.card_instalments,
      'gam3ya_title' => l10n.gam3ya_title,
      'main_recurring' => l10n.main_recurring,
      'analysis_tabMonth' => l10n.analysis_tabMonth,
      'budget_budgets' => l10n.budget_budgets,
      'position_savingsGoals' => l10n.position_savingsGoals,
      'insights_insights' => l10n.insights_insights,
      'home_upcomingPayments' => l10n.home_upcomingPayments,
      'home_cardsAvailableCredit' => l10n.home_cardsAvailableCredit,
      'home_netWorthHistory' => l10n.home_netWorthHistory,
      'home_quickLog' => l10n.home_quickLog,
      _ => key,
    };

/// The comparison line under the month tile.
///
/// It compares this month with the same stretch of last month. When last month
/// has nothing to compare against, it says that; it never claims this month is
/// quiet while the figure above it is not.
({MonthCompare kind, int? pct}) monthCompareLine({
  required double thisMonth,
  required double lastSame,
}) {
  if (thisMonth <= 0) {
    return (kind: MonthCompare.quietThisMonth, pct: null);
  }
  if (lastSame <= 0) {
    return (kind: MonthCompare.quietLastMonth, pct: null);
  }
  final pct = ((thisMonth - lastSame) / lastSame * 100).round();
  return (kind: MonthCompare.percent, pct: pct);
}

/// Which sentence the comparison line is. The words belong to the record, not
/// to this function: it answers with the case and the number, and the caller
/// says it in the language on screen.
enum MonthCompare { quietThisMonth, quietLastMonth, percent }

String _dateLabel(BuildContext context, DateTime d) =>
    AppDate('MMM d', Localizations.localeOf(context).toString()).format(d);

List<_Spec> _buildSpecs() {
  Widget tile(BuildContext c, HomeSize size, IconData icon, String title,
      _TileData Function(AppProvider app, String Function(double) fmt) data,
      Widget screen) {
    final app = c.watch<AppProvider>();
    final hide = app.settings.hideBalance;
    double? first;
    String plain(double v) => formatAmount(v, app.settings.currency);
    String fmt(double v) {
      first ??= v;
      return hide ? '• • •' : plain(v);
    }

    var d = data(app, fmt);
    if (!hide && first != null && d.value == plain(first!)) {
      d = _TileData(d.value, d.subtitle,
          lines: d.lines,
          valueColor: d.valueColor,
          number: first,
          formatter: plain);
    }
    return _DataTile(
        icon: icon,
        title: title,
        size: size,
        data: d,
        onTap: () => _open(c, screen));
  }

  return [
    _Spec('netWorth', 'position_netWorth', Icons.account_balance_outlined, _fullOnly,
        HomeSize.l, (c, s) => const NetWorthCard()),
    _Spec('safeToSpend', 'pacing_dailyBudget', Icons.shield_outlined, _fullOnly,
        HomeSize.l, (c, s) => const SafeToSpendCard()),
    _Spec('accounts', 'accountsOverview_title', Icons.account_balance_wallet_outlined,
        _fullOnly, HomeSize.l, (c, s) => const AccountsOverview()),
    _Spec('debts', 'home_debtsLoans', Icons.handshake_outlined, _allSizes,
        HomeSize.m, (c, size) {
      final l10n = AppLocalizations.of(c)!;
      return tile(c, size, Icons.handshake_outlined, l10n.home_personalDebtsLoans,
          (app, fmt) {
        final owed = app.totalLentMoneyValue;
        final owe = app.totalBorrowedMoneyValue + app.totalOutstandingLoanDebt;
        // One short fact, not a sentence: this tile is half a screen wide and
        // two clauses wrapped it across the width with the total floating at
        // the end. Nothing owed says nothing beyond the zero.
        final String line;
        if (owed < 0.005 && owe < 0.005) {
          line = '';
        } else if (owe < 0.005) {
          line = '${l10n.home_owedToYou} ${fmt(owed)}';
        } else if (owed < 0.005) {
          line = '${l10n.home_youOwe} ${fmt(owe)}';
        } else {
          line = '${l10n.home_owedToYou} ${fmt(owed)} · ${l10n.home_youOwe} ${fmt(owe)}';
        }
        // What falls due next in this module, loans first because a loan has a
        // schedule and a lent record only has a date he chose.
        _TileWhen? when;
        // The same date the loans list shows: the first month that is not
        // answered, on the day the loan actually falls due. Loan.nextDueDate
        // clamps to the 28th and never looks at settled months, so Home and
        // the list disagreed about the same loan.
        final dated = <(Loan, DateTime)>[];
        for (final l in app.loans) {
          if (l.isSettled) continue;
          final when = app.loanEarliestUnsettledDay(l) ?? app.loanNextDue(l);
          if (when != null) dated.add((l, when));
        }
        dated.sort((a, b) => a.$2.compareTo(b.$2));
        if (dated.isNotEmpty) {
          final loan = dated.first.$1;
          when = _whenFor(c, dated.first.$2,
              (plan) => LoanDetailScreen(loan: loan), loan);
        }
        return _TileData(
          fmt(owed - owe),
          line,
          lines: [
            '${l10n.home_owedToYou}: ${fmt(owed)}',
            '${l10n.home_youOwe}: ${fmt(owe)}',
          ],
          valueColor: owed - owe >= 0 ? kSuccessColor : kDangerColor,
          when: when,
        );
      }, const DebtsLoansScreen());
    }),
    _Spec('instalments', 'card_instalments', Icons.credit_score_outlined,
        _allSizes, HomeSize.s, (c, size) {
      final l10n = AppLocalizations.of(c)!;
      return tile(c, size, Icons.credit_score_outlined, l10n.card_instalments,
          (app, fmt) {
        final plans = app.recurring
            .where((r) =>
                r.recurringType == 'installment' &&
                r.paymentType == 'expense' &&
                !r.isInstallmentEnded)
            .toList()
          ..sort((a, b) => a.nextDate.compareTo(b.nextDate));
        final total = plans.fold<double>(0, (s, r) => s + _monthlyOf(r));
        return _TileData(
          fmt(total),
          '${l10n.home_perMonth} · ${l10n.home_activeCount(plans.length, Numerals.count(plans.length))}',
          lines: [
            for (final r in plans.take(3))
              '${r.name} · ${fmt(r.amount)} · ${_dateLabel(c, r.nextDate)}'
          ],
          when: plans.isEmpty ? null : _whenFor(c, plans.first.nextDate,
              (plan) => RecurringDetailScreen(recurring: plan, fmt: fmt), plans.first),
        );
      }, const CardInstalmentsScreen());
    }),
    _Spec('gam3ya', 'gam3ya_title', Icons.groups_2_outlined, _allSizes, HomeSize.s,
        (c, size) {
      final l10n = AppLocalizations.of(c)!;
      return tile(c, size, Icons.groups_2_outlined, l10n.gam3ya_title,
          (app, fmt) {
        final now = clock.now();
        final active = app.gam3yas
            .where((g) =>
                !g.payoutReceived ||
                g.remainingMonths(now, tracked: app.gam3yaTrackedPaid(g.id)) >
                    0)
            .toList();
        final total = active.fold<double>(0, (s, g) => s + g.monthlyAmount);
        return _TileData(
          fmt(total),
          '${l10n.home_perMonth} · ${l10n.home_activeCount(active.length, Numerals.count(active.length))}',
          lines: [
            for (final g in active.take(3)) '${g.name} · ${fmt(g.monthlyAmount)}'
          ],
        );
      }, const Gam3yaScreen());
    }),
    _Spec('recurring', 'main_recurring', Icons.repeat_rounded, _allSizes,
        HomeSize.s, (c, size) {
      final l10n = AppLocalizations.of(c)!;
      return tile(c, size, Icons.repeat_rounded, l10n.main_recurring,
          (app, fmt) {
        final subs = app.recurring
            .where((r) => r.recurringType != 'installment')
            .toList()
          ..sort((a, b) => a.nextDate.compareTo(b.nextDate));
        final total = subs.fold<double>(0, (s, r) => s + _monthlyOf(r));
        return _TileData(
          fmt(total),
          '${l10n.home_perMonth} · ${l10n.home_activeCount(subs.length, Numerals.count(subs.length))}',
          lines: [
            for (final r in subs.take(3))
              '${r.name} · ${fmt(r.amount)} · ${_dateLabel(c, r.nextDate)}'
          ],
          when: subs.isEmpty ? null : _whenFor(c, subs.first.nextDate,
              (plan) => RecurringDetailScreen(recurring: plan, fmt: fmt), subs.first),
        );
      }, const RecurringScreen());
    }),
    _Spec('monthSpend', 'analysis_tabMonth', Icons.trending_up_rounded, _allSizes,
        HomeSize.s, (c, size) {
      return tile(c, size, Icons.trending_up_rounded,
          AppLocalizations.of(c)!.budget_spentThisMonth,
          (app, fmt) {
        final now = clock.now();
        final start = DateTime(now.year, now.month, 1);
        final lastStart = DateTime(now.year, now.month - 1, 1);
        double expense(DateTime a, DateTime b) =>
            FinancialAggregations.periodTotals(app.transactions,
                    start: a,
                    end: b,
                    resolveCurrency: app.txCurrency,
                    convert: app.convertToMain)
                .expense;
        final thisM = expense(start, DateTime(now.year, now.month + 1, 1));
        // Same stretch of last month, so the comparison is fair mid-month.
        final lastEnd = lastStart.add(Duration(days: now.day));
        final cap = start;
        final lastSame = expense(lastStart, lastEnd.isAfter(cap) ? cap : lastEnd);
        final lastAll = expense(lastStart, start);
        final line = monthCompareLine(thisMonth: thisM, lastSame: lastSame);
        final l10n = AppLocalizations.of(c)!;
        final vs = switch (line.kind) {
          MonthCompare.quietThisMonth => l10n.home_noSpendingYetThisMonth,
          MonthCompare.quietLastMonth => l10n.home_noSpendingLastMonth,
          MonthCompare.percent =>
            l10n.home_vsLastMonth(Numerals.percent(line.pct!, showPlus: true)),
        };
        final color = line.pct == null
            ? null
            : (line.pct! <= 0 ? kSuccessColor : kDangerColor);
        return _TileData(fmt(thisM), vs, valueColor: color, lines: [
          l10n.home_lastMonthSoFar(fmt(lastSame)),
          l10n.home_lastMonthTotal(fmt(lastAll)),
          l10n.home_dailyAverage(
              fmt(now.day > 0 ? thisM / now.day : 0)),
        ]);
      }, const PositionScreen(open: PositionOpen.past));
    }),
    _Spec('upcoming', 'home_upcomingPayments', Icons.event_outlined,
        _allSizes, HomeSize.m, (c, size) {
      return tile(c, size, Icons.event_outlined,
          AppLocalizations.of(c)!.home_cashDueIn7Days(7, Numerals.count(7)),
          (app, fmt) {
        final now = clock.now();
        final today = DateTime(now.year, now.month, now.day);
        final soon = app.recurring
            .where((r) =>
                r.paymentType == 'expense' &&
                !r.nextDate.isBefore(today) &&
                r.nextDate.isBefore(today.add(const Duration(days: 8))))
            .toList()
          ..sort((a, b) => a.nextDate.compareTo(b.nextDate));
        final total = soon.fold<double>(0, (s, r) => s + r.amount);
        return _TileData(
          fmt(total),
          soon.isEmpty
              ? AppLocalizations.of(c)!.home_nothingDueIn7Days(7, Numerals.count(7))
              // The count is a figure like any other: it goes through the
              // numeral set, so an Arabic tile does not read "1 دفعة".
              : AppLocalizations.of(c)!.home_paymentsNext(soon.length,
                  Numerals.count(soon.length), soon.first.name),
          lines: [
            for (final r in soon.take(4))
              '${_dateLabel(c, r.nextDate)} · ${r.name} · ${fmt(r.amount)}'
          ],
        );
      }, const RecurringScreen());
    }),
    _Spec('budgets', 'budget_budgets', Icons.pie_chart_outline_rounded, _allSizes,
        HomeSize.m, (c, size) {
      return tile(c, size, Icons.pie_chart_outline_rounded,
          AppLocalizations.of(c)!.budget_budgets, (app, fmt) {
        final rows = <_BudgetTileRow>[];
        for (final b in app.nonOverlappingBudgets) {
          if (b.amount <= 0) continue;
          final name = app.categoryById(b.categoryId)?.name ?? 'Budget';
          // The same pacing the Budgets card reads, from the same function, so
          // the tile cannot print a different figure for the same budget. The
          // allowance is rollover-aware and the figure takes the bills still
          // to come out of it, which is what the card's "left" already does.
          final pace = app.budgetPacing(b);
          final allowance = pace.allowance;
          rows.add(_BudgetTileRow(
            name: name,
            used: allowance <= 0
                ? (pace.spent > 0 ? 1.0 : 0.0)
                : pace.spent / allowance,
            spendable: pace.spendable,
            committed: pace.committed,
          ));
        }
        rows.sort((a, b) => b.used.compareTo(a.used));
        if (rows.isEmpty) {
          return _TileData(
              budgetsEmptyValue(c), AppLocalizations.of(c)!.home_tapToSetBudget);
        }
        final top = rows.first;
        final over = rows.where((r) => r.used >= 1).length;
        final percent = Numerals.percent(top.used * 100);
        // The bills the figure already set aside get their own line rather
        // than a third clause on this one: on a phone the line is cut after
        // about thirty characters, and a cut figure reads as a wrong one
        // ("450....").
        final named = '$percent · ${top.name}';
        return _TileData(
          // The figure is what is his to spend in the budget closest to its
          // limit, not a percentage: the card prints that same amount, and one
          // budget cannot read two different answers on two screens. The
          // percentage stays, small, beside it.
          fmt(top.spendable),
          over > 0
              ? AppLocalizations.of(c)!.home_overBudget('$over', named)
              : named,
          valueColor: top.used >= 1
              ? kDangerColor
              : (top.used >= 0.8 ? Colors.orange : kSuccessColor),
          lines: [
            if (top.committed > 0.005)
              AppLocalizations.of(c)!.home_committedDue(fmt(top.committed)),
            for (final r in rows.take(4))
              '${r.name} · ${Numerals.percent(r.used * 100)}'
          ],
        );
      }, const BudgetScreen());
    }),
    _Spec('cards', 'home_cardsAvailableCredit', Icons.credit_card_outlined,
        _allSizes, HomeSize.s, (c, size) {
      return tile(c, size, Icons.credit_card_outlined,
          AppLocalizations.of(c)!.home_cardsAvailable,
          (app, fmt) {
        // Only a card that really carries a limit: a paylater account is not a
        // credit card, and a card with no limit has no figure to add.
        final cards =
            app.accounts.where((a) => a.showsCreditAvailable).toList();
        // Limit less what each card owes, which for a paylater card is what its
        // instalment plans will still bill. 1.22.11.6.160.
        final avail = cards.fold<double>(
            0, (s, a) => s + (app.cardAvailable(a) ?? 0));
        return _TileData(
            fmt(avail),
            AppLocalizations.of(c)!
                .home_availableCards(cards.length, Numerals.count(cards.length)),
            lines: [
              for (final a in cards.take(4))
                '${a.name} · ${fmt(app.getCreditCardStatement(a).availableCredit)}'
            ]);
      }, const AccountsScreen());
    }),
    _Spec('goals', 'position_savingsGoals', Icons.flag_outlined, _allSizes, HomeSize.s,
        (c, size) {
      return tile(c, size, Icons.flag_outlined,
          AppLocalizations.of(c)!.position_savingsGoals, (app, fmt) {
        final goals = app.savingsGoals;
        final saved = goals.fold<double>(0, (s, g) => s + g.currentAmount);
        final target = goals.fold<double>(0, (s, g) => s + g.targetAmount);
        return _TileData(
          fmt(saved),
          goals.isEmpty
              ? AppLocalizations.of(c)!.home_noGoalsYet
              // No preposition here: the title above is the saved figure, so
              // the pair reads "12,000" over "50,000 · 3 goals". The Arabic
              // table cannot carry a bare "of" without rewriting a name.
              : AppLocalizations.of(c)!.home_targetGoals(
                  fmt(target), goals.length, Numerals.count(goals.length)),
          lines: [
            for (final g in goals.take(3))
              '${g.name} · ${Numerals.percent(g.targetAmount > 0 ? g.currentAmount / g.targetAmount * 100 : 0)}'
          ],
        );
      }, const WishlistScreen());
    }),
    _Spec('insights', 'insights_insights', Icons.insights_rounded, _allSizes,
        HomeSize.s, (c, size) {
      return tile(c, size, Icons.insights_rounded,
          AppLocalizations.of(c)!.insights_insights, (app, fmt) {
        return _TileData(AppLocalizations.of(c)!.home_open,
            AppLocalizations.of(c)!.home_chartsAndTrends);
      }, const PositionScreen(open: PositionOpen.past));
    }),
    _Spec('netWorthTrend', 'home_netWorthHistory', Icons.show_chart_rounded,
        _allSizes, HomeSize.s, (c, size) {
      return tile(c, size, Icons.show_chart_rounded,
          AppLocalizations.of(c)!.home_netWorthHistory,
          (app, fmt) {
        return _TileData(AppLocalizations.of(c)!.home_open,
            AppLocalizations.of(c)!.home_trendOverTime);
      }, const PositionScreen(open: PositionOpen.worth));
    }),
    _Spec('quickLog', 'home_quickLog', Icons.bolt_rounded, _fullOnly, HomeSize.l,
        (c, s) => const PresetsCarousel()),
  ];
}

final List<_Spec> _specs = _buildSpecs();
_Spec? _specOf(String id) {
  for (final s in _specs) {
    if (s.id == id) return s;
  }
  return null;
}

const List<String> kDefaultHomeLayout = [
  'netWorth:l',
  'safeToSpend:l',
  'accounts:l',
  'debts:m',
  'instalments:s',
  'gam3ya:s',
  'monthSpend:s',
  'recurring:s',
  'upcoming:m',
  'budgets:m',
  'quickLog:l',
];

/// Parses saved tokens, dropping unknown ids, duplicates and illegal sizes.
List<HomeLayoutEntry> parseHomeLayout(List<String> tokens) {
  final src = tokens.isEmpty ? kDefaultHomeLayout : tokens;
  final out = <HomeLayoutEntry>[];
  final seen = <String>{};
  for (final t in src) {
    final parts = t.split(':');
    final spec = _specOf(parts.first);
    if (spec == null || !seen.add(spec.id)) continue;
    var size = spec.defaultSize;
    if (parts.length > 1) {
      for (final s in spec.sizes) {
        if (s.token == parts[1]) size = s;
      }
    }
    out.add(HomeLayoutEntry(spec.id, size));
  }
  return out;
}

class HomeDashboard extends StatelessWidget {
  final bool editing;
  const HomeDashboard({super.key, required this.editing});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final layout = parseHomeLayout(app.settings.homeLayout);
    if (editing) return _Editor(layout: layout);

    final rows = <Widget>[];
    var i = 0;
    var anim = 0;
    // The one-time answer, above his own layout: it draws nothing once every
    // reminder is on, or once he has seen it.
    if (!app.settings.remindersAuditSeen) {
      rows.add(FadeSlideIn(
        index: anim++,
        child: const Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: RemindersAuditCard(),
        ),
      ));
    }
    while (i < layout.length) {
      final e = layout[i];
      final spec = _specOf(e.id)!;
      Widget wrap(Widget w) => FadeSlideIn(index: anim++, child: w);
      if (e.size == HomeSize.s) {
        final next = i + 1 < layout.length && layout[i + 1].size == HomeSize.s
            ? layout[i + 1]
            : null;
        final left = spec.builder(context, HomeSize.s);
        final right =
            next != null ? _specOf(next.id)!.builder(context, HomeSize.s) : null;
        rows.add(wrap(Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: left),
                const SizedBox(width: 10),
                Expanded(child: right ?? const SizedBox()),
              ],
            ),
          ),
        )));
        i += next != null ? 2 : 1;
      } else {
        final w = spec.builder(context, e.size);
        final isLegacy = spec.sizes.length == 1;
        rows.add(wrap(isLegacy
            ? w
            : Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: w)));
        i++;
      }
    }
    return Column(children: rows);
  }
}

class _Editor extends StatelessWidget {
  final List<HomeLayoutEntry> layout;
  const _Editor({required this.layout});

  void _save(BuildContext c, List<HomeLayoutEntry> l) =>
      c.read<AppProvider>().updateSetting('homeLayout',
          l.isEmpty ? <String>['none:l'] : l.map((e) => e.token).toList());

  @override
  Widget build(BuildContext context) {
    final used = layout.map((e) => e.id).toSet();
    final hidden = _specs.where((s) => !used.contains(s.id)).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context)!.home_editHint,
            style: TextStyle(
                fontSize: 12.5, color: Ember.muted),
          ),
          const SizedBox(height: 8),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorder: (a, b) {
              final l = List.of(layout);
              if (b > a) b--;
              l.insert(b, l.removeAt(a));
              AppHaptics.tap(context, HapticStrength.light);
              _save(context, l);
            },
            children: [
              for (var i = 0; i < layout.length; i++)
                _EditRow(
                  key: ValueKey(layout[i].id),
                  index: i,
                  entry: layout[i],
                  spec: _specOf(layout[i].id)!,
                  onSize: (s) {
                    final l = List.of(layout);
                    l[i] = HomeLayoutEntry(layout[i].id, s);
                    _save(context, l);
                  },
                  onRemove: () {
                    final l = List.of(layout)..removeAt(i);
                    _save(context, l);
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: hidden.isEmpty
                ? null
                : () => _showGallery(context, hidden, layout),
            icon: const Icon(Icons.add_rounded),
            label: Text(AppLocalizations.of(context)!.home_addWidget),
          ),
          TextButton(
            onPressed: () => context
                .read<AppProvider>()
                .updateSetting('homeLayout', <String>[]),
            child: Text(AppLocalizations.of(context)!.home_resetLayout),
          ),
        ],
      ),
    );
  }

  void _showGallery(
      BuildContext context, List<_Spec> hidden, List<HomeLayoutEntry> layout) {
    showGlassSheet(
      context,
      builder: (ctx) => GlassPane(
        base: Ember.surface,
        child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(AppLocalizations.of(context)!.home_addWidgetTitle,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            for (final s in hidden)
              PressLift(
        listenOnly: true,
        borderRadius: BorderRadius.circular(14),
        shadowBlur: 10,
        child: ListTile(
                leading: Icon(s.icon),
                title: Text(_specTitle(AppLocalizations.of(context)!, s.title)),
                subtitle: Text(s.sizes.length == 1
                    ? AppLocalizations.of(context)!.home_fullWidth
                    : AppLocalizations.of(context)!.home_smallMediumLarge),
                trailing: const Icon(Icons.add_circle_outline_rounded),
                onTap: () {
                  Navigator.pop(ctx);
                  _save(context,
                      [...layout, HomeLayoutEntry(s.id, s.defaultSize)]);
                },
              )),
          ],
        ),
        ),
      ),
    );
  }
}

class _EditRow extends StatelessWidget {
  final int index;
  final HomeLayoutEntry entry;
  final _Spec spec;
  final ValueChanged<HomeSize> onSize;
  final VoidCallback onRemove;
  const _EditRow(
      {super.key,
      required this.index,
      required this.entry,
      required this.spec,
      required this.onSize,
      required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: Ember.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Ember.line),
      ),
      child: Row(children: [
        Icon(spec.icon, size: 20, color: Ember.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_specTitle(AppLocalizations.of(context)!, spec.title),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
              if (spec.sizes.length > 1) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, children: [
                  for (final s in spec.sizes)
                    ChoiceChip(
                      label: Text(s.label(AppLocalizations.of(context)!),
                          style: const TextStyle(fontSize: 11)),
                      selected: entry.size == s,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => onSize(s),
                    ),
                ]),
              ],
            ],
          ),
        ),
        IconButton(
          tooltip: AppLocalizations.of(context)!.home_remove,
          icon: const Icon(Icons.visibility_off_outlined, size: 20),
          onPressed: onRemove,
        ),
        ReorderableDragStartListener(
          index: index,
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.drag_handle_rounded),
          ),
        ),
      ]),
    );
  }
}
