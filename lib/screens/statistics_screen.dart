// lib/screens/statistics_screen.dart
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../providers/app_provider.dart';
import '../providers/aggregations.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'transactions_screen.dart';
import '../utils/month_review.dart';
import '../widgets/transactions/transaction_detail_sheet.dart';
import '../utils/service_localizations.dart';
import '../widgets/analysis_centre_block.dart';
import '../widgets/shared_widgets.dart';
import '../utils/numerals.dart';

class StatisticsScreen extends StatefulWidget {
  /// True when this is drawn as the first tab of AnalysisScreen: the screen
  /// then owns the header and the empty state, so the body is returned bare.
  final bool embedded;
  const StatisticsScreen({super.key, this.embedded = false});
  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String? _filterAccountId; // null = all accounts
  bool _bySubcategory = false;

  /// The chart under the four blocks shows its five largest rows until he asks
  /// for the rest: the centre answers with numbers, and the chart is the one
  /// thing there that answers "where did it go" - five rows answer that, and
  /// the rest is one tap away rather than a wall of small slices.
  bool _showAllCategories = false;
  bool? _cachedBySubcategory;

  List<AppTransaction>? _cachedTxs;
  int _cachedTxCount = -1;
  String? _cachedFirstTxId;
  DateTime? _cachedMonth;
  String? _cachedFilterAccountId;

  List<AppTransaction> _mTxs = [];
  double _expense = 0;
  Map<String, double> _expBycat = {};
  Map<String, String> _expBycatId = {};

  void _computeData(AppProvider app, AppLocalizations l10n) {
    if (identical(_cachedTxs, app.transactions) &&
        _cachedTxCount == app.transactions.length &&
        _cachedFirstTxId == app.transactions.firstOrNull?.id &&
        _cachedMonth == _month &&
        _cachedFilterAccountId == _filterAccountId &&
        _cachedBySubcategory == _bySubcategory) {
      return;
    }
    _cachedTxs = app.transactions;
    _cachedTxCount = app.transactions.length;
    _cachedFirstTxId = app.transactions.firstOrNull?.id;
    _cachedMonth = _month;
    _cachedFilterAccountId = _filterAccountId;
    _cachedBySubcategory = _bySubcategory;

    final mStart = DateTime(_month.year, _month.month, 1);
    final mEnd = DateTime(_month.year, _month.month + 1, 0, 23, 59, 59);

    _mTxs = app.transactions.where((t) {
      if (t.date.isBefore(mStart) || t.date.isAfter(mEnd)) return false;
      if (_filterAccountId != null &&
          !app.txTouchesAccount(t, _filterAccountId!)) {
        return false;
      }
      return true;
    }).toList();

    final mTotals = FinancialAggregations.periodTotals(
      _mTxs,
      accountId: _filterAccountId,
      touchesAccount: app.txTouchesAccount,
      accountShare: app.txShareForAccount,
      resolveCurrency: app.txCurrency,
      convert: app.convertToMain,
    );
    _expense = mTotals.expense;


    _expBycat = {};
    _expBycatId = {};
    final totalsByCatId = FinancialAggregations.categoryTotals(
      _mTxs,
      type: 'expense',
      accountId: _filterAccountId,
      touchesAccount: app.txTouchesAccount,
      accountShare: app.txShareForAccount,
      resolveCurrency: app.txCurrency,
      convert: app.convertToMain,
      resolveCategoryBucket: _bySubcategory ? null : app.rootCategoryIdOf,
      getSplits: (txId) => app.isTransactionSplit(txId)
          ? app.getSplits(txId)
          : const <TransactionSplit>[],
    );
    final sorted = totalsByCatId.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final entry in sorted) {
      final cat = app.categoryById(entry.key);
      final label = _bySubcategory
          ? app.categoryDisplayName(
              entry.key,
              l10n: l10n,
              fallback: l10n.statistics_other,
            )
          : (cat != null
              ? app.localizedCategoryName(cat, l10n)
              : l10n.statistics_other);
      _expBycat[label] = (_expBycat[label] ?? 0) + entry.value;
      _expBycatId[label] = entry.key;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    String fmt(double v) => formatAmount(v, app.settings.currency);

    // Guard stale account filter (account deleted while selected)
    if (_filterAccountId != null &&
        app.accountById(_filterAccountId!) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _filterAccountId = null);
      });
    }

    _computeData(app, l10n);

    // Non-gold accounts for filter chips
    final filterableAccounts = app.accounts.where((a) => !a.isGold).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final content = SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Account filter pills ─────────────────────────────────────
          if (filterableAccounts.length > 1) ...[
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _FilterPill(
                    label: l10n.statistics_allAccounts,
                    color: cs.primary,
                    selected: _filterAccountId == null,
                    onTap: () {
                      AppHaptics.tap(context, HapticStrength.selection);
                      setState(() => _filterAccountId = null);
                    },
                  ),
                  ...filterableAccounts.map((a) => Padding(
                        padding: const EdgeInsetsDirectional.only(start: 8),
                        child: _FilterPill(
                          // The account's own name in the app's language: an
                          // Arabic screen prints the Arabic name when the
                          // account has one, and keeps "CIB" as he typed it.
                          label: a.nameIn(
                              ServiceLocalizations.effectiveLanguageCode),
                          color: Color(a.colorValue),
                          selected: _filterAccountId == a.id,
                          onTap: () {
                            AppHaptics.tap(context, HapticStrength.selection);
                            setState(() => _filterAccountId = a.id);
                          },
                        ),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // ── Month nav ────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: cs.surfaceContainer.withValues(alpha: isDark ? 0.45 : 0.65),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hairlineBorderColor(cs),
              ),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () {
                    AppHaptics.tap(context, HapticStrength.selection);
                    setState(() => _month = DateTime(_month.year, _month.month - 1));
                  }),
              Text(AppDate('MMMM yyyy').format(_month),
                  style:
                      const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () {
                    AppHaptics.tap(context, HapticStrength.selection);
                    setState(() => _month = DateTime(_month.year, _month.month + 1));
                  }),
            ]),
          ),
          const SizedBox(height: 12),

          // ── Summary cards ─────────────────────────────────────────────
          // Four figures for the chosen month. Each one opens the transactions
          // behind it, so no number is a dead end.
          //
          // A month with nothing recorded draws none of them. Four figures at
          // 0.00 are a claim that income was nothing and spending was nothing,
          // which is not the same statement as "nothing was recorded here" and
          // reads as the app having lost the month. The absence is stated in
          // the app's absence ink instead, the same line the year tab draws
          // (D-028).
          if (_mTxs.isEmpty)
            // The app's own empty-state block, centred under the month bar: a
            // lone grey word at the top of a black screen reads as a screen
            // that failed to load, which is a worse lie than the zeros were.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                message: l10n.analysis_noData,
                subMessage: l10n.analysis_noDataSub,
              ),
            )
          else ...[
          // ── The four answers ─────────────────────────────────────────
          // Where this month stands against the last, what a day costs, the
          // biggest single expense, and where the month is heading. Each one
          // opens the list behind it; the other figures this tab used to draw
          // are not deleted, they are simply not the centre any more.
          Builder(builder: (context) {
            final review = monthReview(
              transactions: app.transactions,
              month: _month,
              now: clock.now(),
              accountId: _filterAccountId,
              convert: (amount, currency) =>
                  app.convertToMain(amount, currency),
              resolveCurrency: (t) => t.currency,
            );

            final change = review.expenseChange;
            final ratio = review.expenseChangeRatio;
            final changeText = ratio == null
                ? l10n.centre_noLastMonth
                : (change <= 0
                    ? l10n.centre_lessThanLast(fmt(change.abs()))
                    : l10n.centre_moreThanLast(fmt(change)));

            final biggest = review.biggestExpense;
            // The category's own name in the app's language, the same call the
            // chart below uses: an Arabic screen must not print an English
            // category because the card took a different path to the name.
            final biggestCat = biggest == null
                ? null
                : app.categoryById(biggest.categoryId);
            final biggestName = biggest == null
                ? l10n.centre_noExpense
                : '${biggestCat == null ? biggest.description : app.localizedCategoryName(biggestCat, l10n)}'
                    ' · ${AppDate('d MMM').format(biggest.date)}';

            // Each block opens the list behind its own figure, and the list
            // says how that figure was made: a sum is the rows' own total, an
            // average or a projection is derived from it and says so. A list
            // that showed a near-miss of the block above it would be worse
            // than no list at all.
            final monthName = AppDate('MMMM yyyy').format(_month);
            final monthLabel = l10n.centre_list_monthExpenses(monthName);
            final spent = fmt(review.thisMonth.expense);

            return Column(children: [
              AnalysisCentreBlock(
                label: l10n.centre_vsLast,
                value: spent,
                meaning: changeText,
                color: change <= 0 ? kSuccessColor : kDangerColor,
                onTap: () => _openLedger(
                  type: 'expense',
                  label: monthLabel,
                  note: l10n.centre_list_vsLast(
                      spent, fmt(review.lastMonth.expense)),
                ),
              ),
              const SizedBox(height: 8),
              AnalysisCentreBlock(
                label: l10n.centre_daily,
                value: fmt(review.dailyAverage),
                meaning: l10n.centre_overDays(review.elapsedDays,
                    Numerals.count(review.elapsedDays)),
                color: kWarningColor,
                onTap: () => _openLedger(
                  type: 'expense',
                  label: monthLabel,
                  note: l10n.centre_list_daily(
                    spent,
                    l10n.centre_overDays(review.elapsedDays,
                        Numerals.count(review.elapsedDays)),
                    fmt(review.dailyAverage),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              AnalysisCentreBlock(
                label: l10n.centre_biggest,
                value: fmt(biggest?.amount.abs() ?? 0),
                meaning: biggestName,
                color: kDangerColor,
                // The biggest expense is one row, so the block opens that row
                // rather than a list it would have to be searched in.
                onTap: biggest == null
                    ? () => _openLedger(type: 'expense', label: monthLabel)
                    : () {
                        AppHaptics.tap(context, HapticStrength.selection);
                        showTransactionDetailSheet(context, transaction: biggest);
                      },
              ),
              const SizedBox(height: 8),
              AnalysisCentreBlock(
                label: l10n.centre_heading,
                value: review.monthIsOver || review.paceIsMeaningful
                    ? fmt(review.projectedExpense)
                    : '\u2014',
                meaning: review.monthIsOver
                    ? l10n.centre_monthClosed
                    : (review.paceIsMeaningful
                        ? l10n.centre_atThisPace(
                            review.daysInMonth,
                            Numerals.count(review.daysInMonth))
                        : l10n.centre_tooEarly),
                color: kAssetsColor,
                onTap: () => _openLedger(
                  type: 'expense',
                  label: monthLabel,
                  // A finished month has no forecast to reconcile, so the
                  // note gives the sum, the days and the day it came to -
                  // which is the figure the block shows.
                  note: review.monthIsOver
                      ? l10n.centre_list_closed(spent)
                      : (review.paceIsMeaningful
                          ? l10n.centre_list_heading(
                              spent,
                              fmt(review.projectedExpense),
                              l10n.centre_atThisPace(
                                  review.daysInMonth,
                                  Numerals.count(review.daysInMonth)),
                            )
                          : l10n.centre_tooEarly),
                ),
              ),
            ]);
          }),
          ],
          const SizedBox(height: 16),

          // ── Expense pie ───────────────────────────────────────────────
          if (_expBycat.isNotEmpty)
            Builder(builder: (context) {
              final entries = _expBycat.entries.toList();
              final chartColors = resolveCategoryChartColors(
                entries
                    .map((e) =>
                        app.categoryById(_expBycatId[e.key] ?? '')?.colorValue)
                    .toList(),
                cs,
              );
              // The ring and the legend are one list, always: the five named
              // categories and, while the rest are folded away, one grey slice
              // that holds them. A ring whose colours have no name is a chart
              // he has to guess at, and the guess is the thing he will ask
              // about first.
              final folded = !_showAllCategories && entries.length > 5;
              final shownIndexes = [
                for (var i = 0; i < entries.length; i++)
                  if (!folded || i < 5) i
              ];
              final restIndexes = [
                for (var i = 0; i < entries.length; i++)
                  if (folded && i >= 5) i
              ];
              final restTotal = restIndexes.fold<double>(
                  0, (sum, i) => sum + entries[i].value);
              final restColor = cs.onSurfaceVariant.withValues(alpha: 0.35);
              double pctOf(double v) =>
                  _expense > 0 ? v / _expense * 100 : 0.0;

              return Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainer
                      .withValues(alpha: isDark ? 0.45 : 0.65),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hairlineBorderColor(cs),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(l10n.statistics_expensesByCategory,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14)),
                            ),
                            SegmentedButton<bool>(
                              showSelectedIcon: false,
                              // The chosen side wears the same accent the
                              // account chips above it wear, so one rule
                              // covers both: selected is the accent ground
                              // with its own text, not a pale block that
                              // pulls the eye to the side that is off.
                              style: ButtonStyle(
                                visualDensity: VisualDensity.compact,
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                backgroundColor:
                                    WidgetStateProperty.resolveWith((states) =>
                                        states.contains(WidgetState.selected)
                                            ? cs.primary
                                            : Colors.transparent),
                                foregroundColor:
                                    WidgetStateProperty.resolveWith((states) =>
                                        states.contains(WidgetState.selected)
                                            ? cs.onPrimary
                                            : cs.onSurfaceVariant),
                                side: WidgetStateProperty.resolveWith(
                                    (states) => BorderSide(
                                          color: states.contains(
                                                  WidgetState.selected)
                                              ? cs.primary
                                              : hairlineBorderColor(cs),
                                        )),
                              ),
                              segments: [
                                ButtonSegment<bool>(
                                  value: false,
                                  label: Text(l10n.statistics_byCategory,
                                      style: const TextStyle(fontSize: 10)),
                                ),
                                ButtonSegment<bool>(
                                  value: true,
                                  label: Text(l10n.statistics_bySubcategory,
                                      style: const TextStyle(fontSize: 10)),
                                ),
                              ],
                              selected: {_bySubcategory},
                              onSelectionChanged: (s) {
                                AppHaptics.tap(
                                    context, HapticStrength.selection);
                                setState(() => _bySubcategory = s.first);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 200,
                          child: PieChart(PieChartData(
                            sections: [
                              for (final i in shownIndexes)
                                PieChartSectionData(
                                  value: entries[i].value,
                                  color: chartColors[i],
                                  radius: 60,
                                  title: Numerals.percent(
                                      pctOf(entries[i].value),
                                      decimals: 0),
                                  titleStyle: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                              // The folded categories keep their share of the
                              // ring in one grey slice, so the ring still adds
                              // up to the month and every colour on it has a
                              // name under it.
                              if (restIndexes.isNotEmpty)
                                PieChartSectionData(
                                  value: restTotal,
                                  color: restColor,
                                  radius: 60,
                                  title: Numerals.percent(pctOf(restTotal),
                                      decimals: 0),
                                  titleStyle: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                            ],
                            sectionsSpace: 2,
                            centerSpaceRadius: 32,
                          )),
                        ),
                        const SizedBox(height: 10),

                        // Legend with category-matched color bars
                        ...shownIndexes.map((i) {
                          final entry = entries[i];
                          final color = chartColors[i];
                          final pct = pctOf(entry.value);
                          final catId = _expBycatId[entry.key];
                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: catId == null
                                ? null
                                : () {
                                    AppHaptics.tap(
                                        context, HapticStrength.selection);
                                    Navigator.push(
                                      context,
                                      ExpensyRoute(
                                        builder: (_) => TransactionsScreen(
                                          initialCategoryId: catId,
                                          initialAccountId: _filterAccountId,
                                        ),
                                      ),
                                    );
                                  },
                            child: Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                            color: color,
                                            shape: BoxShape.circle)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(entry.key,
                                          style: const TextStyle(fontSize: 11)),
                                    ),
                                    Text(
                                      '${fmt(entry.value)} · ${Numerals.percent(pct)}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: color,
                                      ),
                                    ),
                                  ]),
                                  const SizedBox(height: 3),
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(start: 16),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(3),
                                      child: LinearProgressIndicator(
                                        value: (pct / 100).clamp(0.0, 1.0),
                                        minHeight: 3,
                                        backgroundColor:
                                            color.withValues(alpha: 0.14),
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                color),
                                      ),
                                    ),
                                  ),
                                ]),
                          ),
                          );
                        }),
                        // The folded categories, as the grey slice above
                        // them: one row, one name, one figure.
                        if (restIndexes.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                            color: restColor,
                                            shape: BoxShape.circle)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(l10n.statistics_other,
                                          style: const TextStyle(fontSize: 11)),
                                    ),
                                    Text(
                                      '${fmt(restTotal)} · ${Numerals.percent(pctOf(restTotal))}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ]),
                                  const SizedBox(height: 3),
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                        start: 16),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(3),
                                      child: LinearProgressIndicator(
                                        value:
                                            (pctOf(restTotal) / 100).clamp(0.0, 1.0),
                                        minHeight: 3,
                                        backgroundColor:
                                            restColor.withValues(alpha: 0.14),
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                restColor),
                                      ),
                                    ),
                                  ),
                                ]),
                          ),
                        if (!_showAllCategories && entries.length > 5)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton(
                              onPressed: () {
                                AppHaptics.tap(
                                    context, HapticStrength.selection);
                                setState(() => _showAllCategories = true);
                              },
                              child: Text(
                                l10n.centre_showAllCategories(
                                    entries.length - 5,
                                    Numerals.count(entries.length - 5)),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                      ]),
                ),
              );
            }),
          // ── The figures the centre does not carry ─────────────────────
          // Income, net and the savings rate were cards here before the four
          // blocks took the centre. They are not deleted and not folded into
          // the blocks: they sit under the chart, quieter, each still opening
          // the rows behind it. Expenses is not repeated here - the whole
          // screen is about it, and a fifth figure saying the same number is
          // padding.
          if (_mTxs.isNotEmpty) ...[
            const SizedBox(height: 20),
            Builder(builder: (context) {
              final review = monthReview(
                transactions: app.transactions,
                month: _month,
                now: clock.now(),
                accountId: _filterAccountId,
                convert: (amount, currency) => app.convertToMain(amount, currency),
                resolveCurrency: (t) => t.currency,
              );
              final monthName = AppDate('MMMM yyyy').format(_month);
              final income = review.thisMonth.income;
              final expense = review.thisMonth.expense;
              final net = income - expense;
              final incomeCount = _mTxs.where((t) => t.type == 'income').length;
              // A rate against nothing is not a rate. With no income recorded
              // the row says so in words instead of dividing by zero and
              // printing a percentage of nothing.
              final rateText =
                  income > 0 ? Numerals.percent(net / income * 100, decimals: 0) : '—';
              return Column(children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(l10n.centre_moreFigures,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 8),
                AnalysisCentreBlock(
                  label: l10n.statistics_income,
                  value: fmt(income),
                  meaning: l10n.transactions_entriesCount(
                      incomeCount, Numerals.count(incomeCount)),
                  color: kSuccessColor,
                  onTap: () => _openLedger(
                    type: 'income',
                    label: l10n.centre_list_monthIncome(monthName),
                  ),
                ),
                const SizedBox(height: 8),
                AnalysisCentreBlock(
                  label: l10n.statistics_net,
                  value: fmt(net),
                  meaning: '${fmt(income)} − ${fmt(expense)}',
                  color: net >= 0 ? kSuccessColor : kDangerColor,
                  onTap: () => _openLedger(
                    type: 'all',
                    label: l10n.centre_list_monthNet(monthName),
                    note: '${fmt(income)} − ${fmt(expense)}',
                  ),
                ),
                const SizedBox(height: 8),
                AnalysisCentreBlock(
                  label: l10n.analysis_savingsRate,
                  value: rateText,
                  meaning: income > 0
                      ? l10n.centre_savedOf(fmt(net), fmt(income))
                      : l10n.centre_noIncome,
                  color: kWarningColor,
                  onTap: () => _openLedger(
                    type: 'all',
                    label: l10n.analysis_savingsRate,
                    note: income > 0
                        ? l10n.centre_savedOf(fmt(net), fmt(income))
                        : l10n.centre_noIncome,
                  ),
                ),
              ]);
            }),
          ],
          const SizedBox(height: 40),
        ]),
      );

    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.statistics_statistics,
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: content,
    );
  }


  /// Opens the ledger on the transactions behind a figure.
  ///
  /// The block's sentence is about the month on the bar, so the list is too:
  /// opened from January, "4,100 more than last month" used to lead to every
  /// expense ever recorded, December included. The figure and the list behind
  /// it have to be about the same month or the block is a dead end that looks
  /// like an answer.
  void _openLedger({
    required String type,
    String? label,
    String? note,
    String? categoryId,
    DateTime? from,
    DateTime? to,
  }) {
    AppHaptics.tap(context, HapticStrength.selection);
    Navigator.push(
      context,
      ExpensyRoute(
        builder: (_) => TransactionsScreen(
          initialType: type,
          initialAccountId: _filterAccountId,
          initialCategoryId: categoryId,
          initialFrom: from ?? DateTime(_month.year, _month.month, 1),
          initialTo: to ?? DateTime(_month.year, _month.month + 1, 0, 23, 59, 59),
          contextLabel: label,
          contextNote: note,
        ),
      ),
    );
  }
}

/// Colored filter pill — solid fill when selected, tinted border + text idle.
/// Matches the style used in TransactionsScreen.
class _FilterPill extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _FilterPill({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : color.withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : color,
          ),
        ),
      ),
    );
  }
}
