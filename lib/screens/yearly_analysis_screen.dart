// lib/screens/yearly_analysis_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'transactions_screen.dart';
import '../widgets/analysis_figure.dart';
import '../widgets/shared_widgets.dart';
import '../utils/numerals.dart';

const _kGreenAccent = kSuccessColor;

class YearlyMonthData {
  /// What was actually recorded in this month, in the main currency.
  ///
  /// The projections that used to sit beside it - recurring payments, loans,
  /// lent and borrowed money, each with its own list and its own total - are
  /// gone with the month card that expanded them. The year tab draws the
  /// recorded figures and the month tab's shape, and a forecast nobody could
  /// open was dead weight on every rebuild of this map.
  double actualInflow = 0;
  double actualOutflow = 0;

  /// The recorded figures the month actually produced.
  double get totalInflow => actualInflow;
  double get totalOutflow => actualOutflow;
  double get netFlow => actualInflow - actualOutflow;

  bool get hasActual => actualInflow != 0 || actualOutflow != 0;

  bool get isEmpty => !hasActual;
}

Map<int, Map<int, YearlyMonthData>> buildYearlyAnalysis(AppProvider app) {
  final buckets = <int, Map<int, YearlyMonthData>>{};
  YearlyMonthData bucket(DateTime d) => buckets
      .putIfAbsent(d.year, () => {})
      .putIfAbsent(d.month, () => YearlyMonthData());

  // 0. What was actually recorded, month by month. This is the cash flow the
  // tab reports; everything below it is a projection and is labelled as one.
  for (final t in app.transactions) {
    if (app.isExcludedFromReporting(t)) continue;
    final amount = app.convertToMain(t.amount, app.txCurrency(t));
    final b = bucket(t.date);
    if (t.type == 'income') {
      b.actualInflow += amount;
    } else if (t.type == 'expense') {
      b.actualOutflow += amount;
    }
  }

  return buckets;
}

class YearlyAnalysisScreen extends StatefulWidget {
  /// True when this is drawn as the year tab of AnalysisScreen: the screen
  /// then owns the header and the empty state, so the body is returned bare.
  final bool embedded;
  const YearlyAnalysisScreen({super.key, this.embedded = false});

  @override
  State<YearlyAnalysisScreen> createState() => _YearlyAnalysisScreenState();
}

class _YearlyAnalysisScreenState extends State<YearlyAnalysisScreen> {
  late int _selectedYear;
  Map<int, Map<int, YearlyMonthData>>? _cachedAllData;
  List<RecurringPayment>? _cachedRecurring;
  List<Loan>? _cachedLoans;
  List<LendedMoney>? _cachedLended;
  Map<String, double>? _cachedRates;
  String? _cachedCurrency;
  List<Account>? _cachedAccounts;
  @override
  void initState() {
    super.initState();
    _selectedYear = DateTime.now().year;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final app = context.watch<AppProvider>();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_cachedAllData == null ||
        !identical(_cachedRecurring, app.recurring) ||
        !identical(_cachedLoans, app.loans) ||
        !identical(_cachedLended, app.lended) ||
        !identical(_cachedRates, app.exchangeRates) ||
        _cachedCurrency != app.settings.currency ||
        !identical(_cachedAccounts, app.accounts)) {
      _cachedRecurring = app.recurring;
      _cachedLoans = app.loans;
      _cachedLended = app.lended;
      _cachedRates = app.exchangeRates;
      _cachedCurrency = app.settings.currency;
      _cachedAccounts = app.accounts;
      _cachedAllData = buildYearlyAnalysis(app);
    }

    final allData = _cachedAllData!;
    final yearData = allData[_selectedYear] ?? {};

    double totalInflow = 0;
    double totalOutflow = 0;
    bool hasAnyDataInApp = false;

    for (final monthData in allData.values) {
      for (final m in monthData.values) {
        if (!m.isEmpty) {
          hasAnyDataInApp = true;
          break;
        }
      }
      if (hasAnyDataInApp) break;
    }

    for (final m in yearData.values) {
      totalInflow += m.totalInflow;
      totalOutflow += m.totalOutflow;
    }
    final netCashFlow = totalInflow - totalOutflow;

    final content = !hasAnyDataInApp
          ? EmptyState(
              icon: Icons.calendar_month_outlined,
              message: l10n.yearly_noData,
              subMessage: l10n.yearly_noDataSub,
            )
          : Column(
              children: [
                // Year Navigator Row
                Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer.withValues(alpha: isDark ? 0.35 : 0.55),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: hairlineBorderColor(cs),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () {
                          AppHaptics.tap(context, HapticStrength.selection);
                          setState(() => _selectedYear--);
                        },
                      ),
                      Text(
                        '$_selectedYear',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 18),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: () {
                          AppHaptics.tap(context, HapticStrength.selection);
                          setState(() => _selectedYear++);
                        },
                      ),
                    ],
                  ),
                ),

                // Summary cards row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: AnalysisFigure(
                          label: l10n.yearly_totalInflow,
                          value: formatAmount(totalInflow, app.settings.currency),
                          color: _kGreenAccent,
                          onTap: () => _openYearLedger(type: 'income'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AnalysisFigure(
                          label: l10n.yearly_totalOutflow,
                          value: formatAmount(totalOutflow, app.settings.currency),
                          color: cs.error,
                          onTap: () => _openYearLedger(type: 'expense'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AnalysisFigure(
                          label: l10n.yearly_netCashFlow,
                          value: formatAmount(netCashFlow, app.settings.currency),
                          color: netCashFlow >= 0 ? cs.primary : cs.error,
                          onTap: () => _openYearLedger(type: 'all'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Month List
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 60),
                    itemCount: 12,
                    itemBuilder: (context, index) {
                      final monthNum = index + 1;
                      final monthDate = DateTime(_selectedYear, monthNum);
                      final monthData = yearData[monthNum] ?? YearlyMonthData();
                      return _MonthRow(
                        month: monthDate,
                        data: monthData,
                        currency: app.settings.currency,
                        onOpen: (type) =>
                            _openMonthLedger(monthDate, type: type),
                      );
                    },
                  ),
                ),
              ],
            );

    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.yearly_title,
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: content,
    );
  }

  /// Opens the ledger on one month's transactions. The year tab's month rows
  /// draw the month tab's figures, so each one leads where the month tab's
  /// same figure leads, narrowed to that month.
  void _openMonthLedger(DateTime month, {required String type}) {
    AppHaptics.tap(context, HapticStrength.selection);
    Navigator.push(
      context,
      ExpensyRoute(
        builder: (_) => TransactionsScreen(
          initialType: type,
          initialFrom: DateTime(month.year, month.month, 1),
          initialTo: DateTime(month.year, month.month + 1, 1)
              .subtract(const Duration(seconds: 1)),
        ),
      ),
    );
  }

  /// Opens the ledger on the year's transactions behind a figure, the way the
  /// month tab opens its own. A figure with nothing behind it is not drawn.
  void _openYearLedger({required String type}) {
    AppHaptics.tap(context, HapticStrength.selection);
    Navigator.push(
      context,
      ExpensyRoute(
        builder: (_) => TransactionsScreen(
          initialType: type,
          initialFrom: DateTime(_selectedYear, 1, 1),
          initialTo: DateTime(_selectedYear, 12, 31, 23, 59, 59),
        ),
      ),
    );
  }
}

/// One month on the year tab.
///
/// This replaces the twelve `_MonthCard`s the tab used to draw. Those were a
/// second way of showing a month - a card with its own header, its own icon,
/// its own colours and an expander - while the month tab showed the same facts
/// as figures that open the ledger behind them. The ruling is that the year tab
/// reuses the month tab's shape rather than sitting on top of it, so a month
/// here is the month's name and the same three figures, each one opening that
/// month's transactions.
class _MonthRow extends StatelessWidget {
  final DateTime month;
  final YearlyMonthData data;
  final String currency;
  final void Function(String type) onOpen;

  const _MonthRow({
    required this.month,
    required this.data,
    required this.currency,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    // The screen's language, not the global one: a frame harness and a test
    // both draw Arabic without setting `Numerals.languageCode`, and a month
    // name spelled in English is the same defect there as on a phone.
    final monthName =
        AppDate('MMMM', Localizations.localeOf(context).toString())
            .format(month);
    final empty = data.actualInflow == 0 && data.actualOutflow == 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark ? 0.45 : 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairlineBorderColor(cs)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(monthName,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: empty ? cs.onSurface.withValues(alpha: 0.45) : null)),
            ),
            // A month with nothing in it still answers "what happened in May".
            // A bare bar that says only its name is worse than the card it
            // replaced, which said "No Data" in the app's own absence ink.
            if (empty)
              Text(l10n.yearly_noDataBadge,
                  style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.5))),
          ]),
          if (!empty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: AnalysisFigure(
                  label: l10n.statistics_income,
                  value: formatAmount(data.actualInflow, currency),
                  color: kSuccessColor,
                  onTap: () => onOpen('income'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnalysisFigure(
                  label: l10n.statistics_expenses,
                  value: formatAmount(data.actualOutflow, currency),
                  color: kDangerColor,
                  onTap: () => onOpen('expense'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnalysisFigure(
                  label: l10n.statistics_net,
                  value: formatAmount(data.netFlow, currency),
                  color: data.netFlow >= 0 ? kAssetsColor : kWarningColor,
                  onTap: () => onOpen('all'),
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// One month on the year tab.
///
/// This replaces the twelve `_MonthCard`s the tab used to draw. Those were a
/// second way of showing a month - a card with its own header, its own icon,
/// its own colours and an expander - while the month tab showed the same facts
/// as figures that open the ledger behind them. The ruling is that the year tab
/// reuses the month tab's shape rather than sitting on top of it, so a month
/// here is the month's name and the same three figures, each one opening that
/// month's transactions.
class _MonthRow extends StatelessWidget {
  final DateTime month;
  final YearlyMonthData data;
  final String currency;
  final void Function(String type) onOpen;

  const _MonthRow({
    required this.month,
    required this.data,
    required this.currency,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    // The screen's language, not the global one: a frame harness and a test
    // both draw Arabic without setting `Numerals.languageCode`, and a month
    // name spelled in English is the same defect there as on a phone.
    final monthName =
        AppDate('MMMM', Localizations.localeOf(context).toString())
            .format(month);
    final empty = data.actualInflow == 0 && data.actualOutflow == 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark ? 0.45 : 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairlineBorderColor(cs)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(monthName,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: empty ? cs.onSurface.withValues(alpha: 0.45) : null)),
            ),
            // A month with nothing in it still answers "what happened in May".
            // A bare bar that says only its name is worse than the card it
            // replaced, which said "No Data" in the app's own absence ink.
            if (empty)
              Text(l10n.yearly_noDataBadge,
                  style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.5))),
          ]),
          if (!empty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: AnalysisFigure(
                  label: l10n.statistics_income,
                  value: formatAmount(data.actualInflow, currency),
                  color: kSuccessColor,
                  onTap: () => onOpen('income'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnalysisFigure(
                  label: l10n.statistics_expenses,
                  value: formatAmount(data.actualOutflow, currency),
                  color: kDangerColor,
                  onTap: () => onOpen('expense'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnalysisFigure(
                  label: l10n.statistics_net,
                  value: formatAmount(data.netFlow, currency),
                  color: data.netFlow >= 0 ? kAssetsColor : kWarningColor,
                  onTap: () => onOpen('all'),
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}
