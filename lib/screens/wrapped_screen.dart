// note: Story-style multi-slide financial review ("Expensy Wrapped") summarizing period income, top categories, and savings habits.
// All state mutations and queries route through AppProvider to preserve UI-DB decoupling.
// Follows Material 3 and AMOLED surface conventions via popupSurfaceColor(cs) and semantic constants.
// lib/screens/wrapped_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../widgets/shared_widgets.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../theme/ember.dart';
import '../utils/haptics.dart';
import '../utils/numerals.dart';

// ── class WrappedScreen ──────────────────────────────────────────────────────────
// Encapsulates UI state and rendering logic for WrappedScreen.
class WrappedScreen extends StatefulWidget {
  final DateTime? initialMonth;

  /// True when this is drawn as the Wrapped tab of AnalysisScreen. The tab owns
  /// the header, so the story drops its own close button and its Scaffold.
  final bool embedded;

  const WrappedScreen({super.key, this.initialMonth, this.embedded = false});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

// ── class _WrappedScreenState ──────────────────────────────────────────────────────────
// Encapsulates UI state and rendering logic for _WrappedScreenState.
class _WrappedScreenState extends State<WrappedScreen>
    with SingleTickerProviderStateMixin {
  late DateTime _selectedMonth;
  late final PageController _pageController;
  late final AnimationController _animController;
  int _currentPage = 0;
  static const int _slideCount = 5;
  static const int _slideDurationMs = 5000;
  bool _obscureAmounts = false;
  bool _isPaused = false;

  @override
  // Initializes controllers and local state from widget parameters.
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = widget.initialMonth ??
        (now.day <= 5
            ? DateTime(now.year, now.month - 1, 1)
            : DateTime(now.year, now.month, 1));

    _pageController = PageController();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _slideDurationMs),
    );

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (_currentPage < _slideCount - 1) {
          _nextPage();
        }
      }
    });

    _animController.forward();
  }

  @override
  // Disposes controllers and listeners to prevent memory leaks.
  void dispose() {
    _animController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  // Helper method `_nextPage`: handles user action or computes derived UI state.
  void _nextPage() {
    if (_currentPage < _slideCount - 1) {
      AppHaptics.tap(context);
      _currentPage++;
      _pageController.animateToPage(
        _currentPage,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      _animController.reset();
      if (_currentPage < _slideCount - 1) {
        _animController.forward();
      }
      setState(() {});
    }
  }

  // Helper method `_prevPage`: handles user action or computes derived UI state.
  void _prevPage() {
    if (_currentPage > 0) {
      AppHaptics.tap(context);
      _currentPage--;
      _pageController.animateToPage(
        _currentPage,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      _animController.reset();
      _animController.forward();
      setState(() {});
    }
  }

  // Helper method `_restart`: handles user action or computes derived UI state.
  void _restart() {
    AppHaptics.tap(context);
    _currentPage = 0;
    _pageController.jumpToPage(0);
    _animController.reset();
    _animController.forward();
    setState(() {});
  }

  // Helper method `_pause`: handles user action or computes derived UI state.
  void _pause() {
    if (!_isPaused) {
      _isPaused = true;
      _animController.stop();
    }
  }

  // Helper method `_resume`: handles user action or computes derived UI state.
  void _resume() {
    if (_isPaused) {
      _isPaused = false;
      _animController.forward();
    }
  }

  // Helper method `_formatAmount`: handles user action or computes derived UI state.
  String _formatAmount(double amount, AppProvider app) {
    if (_obscureAmounts) return '***';
    return formatAmount(amount, app.settings.currency);
  }

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final wrappedData = app.getWrappedData(_selectedMonth);
    final monthName = AppDate('MMMM yyyy').format(_selectedMonth);

    // A month with nothing recorded is not a story of zeros. Five slides that
    // say 0, 0% and "no top category" read as a broken screen rather than a
    // quiet month, so the tab states the absence once, in the app's own
    // empty-state block, and the same words the other two Analysis tabs use
    // (D-028). The test is the month's own transactions, not the totals: a
    // month whose income and spending cancel out still has a story.
    final monthStart = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final monthEnd = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    final nothingRecorded = !app.transactions.any((t) =>
        !t.date.isBefore(monthStart) && t.date.isBefore(monthEnd));
    if (nothingRecorded) {
      final empty = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyState(
            icon: Icons.receipt_long_outlined,
            message: l10n.analysis_noData,
            subMessage: l10n.analysis_noDataSub,
          ),
        ),
      );
      if (widget.embedded) return empty;
      return Scaffold(backgroundColor: cs.surface, body: SafeArea(child: empty));
    }

    // Render the story. Inside AnalysisScreen the tab supplies the surface and
    // the way out, so only the story itself is returned.
    final story = SafeArea(
        child: Stack(
          children: [
            // ── Slides PageView ──────────────────────────────────────────
            PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _BigPictureSlide(
                  data: wrappedData,
                  monthName: monthName,
                  formatAmount: (amt) => _formatAmount(amt, app),
                ),
                _TopCategorySlide(
                  data: wrappedData,
                  monthName: monthName,
                  formatAmount: (amt) => _formatAmount(amt, app),
                ),
                _BiggestSplurgeSlide(
                  data: wrappedData,
                  monthName: monthName,
                  formatAmount: (amt) => _formatAmount(amt, app),
                ),
                _HeroHabitSlide(
                  data: wrappedData,
                  monthName: monthName,
                ),
                _ReceiptSummarySlide(
                  data: wrappedData,
                  monthName: monthName,
                  obscureAmounts: _obscureAmounts,
                  onToggleObscure: () {
                    AppHaptics.tap(context);
                    setState(() => _obscureAmounts = !_obscureAmounts);
                  },
                  onReplay: _restart,
                  formatAmount: (amt) => _formatAmount(amt, app),
                ),
              ],
            ),

            // ── Story Tap Overlay (Slides 0-3) ───────────────────────────
            if (_currentPage < _slideCount - 1)
              Positioned.fill(
                child: Row(
                  children: [
                    Expanded(
                      flex: 35,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: _prevPage,
                        onLongPressStart: (_) => _pause(),
                        onLongPressEnd: (_) => _resume(),
                      ),
                    ),
                    Expanded(
                      flex: 65,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: _nextPage,
                        onLongPressStart: (_) => _pause(),
                        onLongPressEnd: (_) => _resume(),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Header: Progress Indicators & Close Button ───────────────
              Positioned(
                top: 10,
                left: 16,
                right: 16,
                child: Column(
                  children: [
                    Row(
                      children: List.generate(_slideCount, (index) {
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2.5),
                            child: _ProgressSegment(
                              index: index,
                              currentIndex: _currentPage,
                              animController: _animController,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: cs.primaryContainer.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.auto_awesome_rounded,
                                  size: 16, color: cs.primary),
                              const SizedBox(width: 6),
                              Text(
                                l10n.wrapped_title,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: cs.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (!widget.embedded)
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  cs.surfaceContainerHighest.withValues(alpha: 0.8),
                              foregroundColor: cs.onSurface,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    if (widget.embedded) return story;
    return Scaffold(
      backgroundColor: cs.surface,
      body: story,
    );
  }
}

// ── class _ProgressSegment ──────────────────────────────────────────────────────────
// Encapsulates UI state and rendering logic for _ProgressSegment.
class _ProgressSegment extends StatelessWidget {
  final int index;
  final int currentIndex;
  final AnimationController animController;

  const _ProgressSegment({
    required this.index,
    required this.currentIndex,
    required this.animController,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Container(
        height: 3.5,
        color: cs.onSurface.withValues(alpha: 0.15),
        child: AnimatedBuilder(
          animation: animController,
          builder: (context, child) {
            double value = 0.0;
            if (index < currentIndex) {
              value = 1.0;
            } else if (index == currentIndex) {
              value = animController.value;
            }
            return FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: value,
              child: Container(color: cs.primary),
            );
          },
        ),
      ),
    );
  }
}

// ── Slide 1: The Big Picture ────────────────────────────────────────────────
class _BigPictureSlide extends StatelessWidget {
  final ExpensyWrappedData data;
  final String monthName;
  final String Function(double) formatAmount;

  const _BigPictureSlide({
    required this.data,
    required this.monthName,
    required this.formatAmount,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    // What the month actually says, rather than a heading over it. A month that
    // spent more than it took in has not saved anything, so neither the row nor
    // the rate below may call that saving; a month with no income at all has no
    // rate to give, and says so instead of printing a zero.
    final net = data.netSaved;
    final hasIncome = data.totalInflow > 0;
    final rate = hasIncome ? (net / data.totalInflow) * 100 : 0.0;

    // Render SingleChildScrollView layout container.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.account_balance_wallet_rounded,
                size: 40, color: cs.primary),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.wrapped_theBigPicture,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          // Body copy, not a headline: it reads from the start edge, which
          // is the right edge on an Arabic screen, instead of being centred.
          SizedBox(
            width: double.infinity,
            child: Text(
              l10n.wrapped_howMoneyMoved(monthName),
              style: TextStyle(
                fontSize: 14,
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.start,
            ),
          ),
          const SizedBox(height: 36),
          _MetricCard(
            title: l10n.wrapped_totalInflow,
            amount: formatAmount(data.totalInflow),
            color: kSuccessColor,
            icon: Icons.arrow_downward_rounded,
          ),
          const SizedBox(height: 12),
          _MetricCard(
            title: l10n.wrapped_totalOutflow,
            amount: formatAmount(data.totalOutflow),
            color: kDangerColor,
            icon: Icons.arrow_upward_rounded,
          ),
          const SizedBox(height: 12),
          _MetricCard(
            title: net >= 0 ? l10n.wrapped_netSavings : l10n.wrapped_netLoss,
            amount: formatAmount(net),
            color: data.netSaved >= 0 ? cs.primary : kWarningColor,
            icon: data.netSaved >= 0 ? Icons.savings_rounded : Icons.money_off_rounded,
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // The icon follows the line: a saving month gets the mark for
                // it, a month that overspent does not.
                Icon(
                    !hasIncome
                        ? Icons.info_outline_rounded
                        : net >= 0
                            ? Icons.stars_rounded
                            : Icons.trending_down_rounded,
                    color: cs.primary,
                    size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    !hasIncome
                        ? l10n.wrapped_noIncomeNoRate(monthName)
                        : net >= 0
                            ? l10n.wrapped_savingsRate(
                                Numerals.percent(rate, decimals: 1))
                            : l10n.wrapped_overspentBy(
                                Numerals.percent(rate.abs(), decimals: 1)),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── class _MetricCard ──────────────────────────────────────────────────────────
// Encapsulates UI state and rendering logic for _MetricCard.
class _MetricCard extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;
  final IconData icon;

  const _MetricCard({
    required this.title,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Render Container layout container.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Slide 2: Top Spending Category ──────────────────────────────────────────
class _TopCategorySlide extends StatelessWidget {
  final ExpensyWrappedData data;
  final String monthName;
  final String Function(double) formatAmount;

  const _TopCategorySlide({
    required this.data,
    required this.monthName,
    required this.formatAmount,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    final cat = data.topCategoryId != null
        ? app.categoryById(data.topCategoryId!)
        : null;
    final catName = cat != null
        ? app.localizedCategoryName(cat, l10n)
        : l10n.insights_other;
    final catColor = cat != null ? Color(cat.colorValue) : cs.primary;
    // A month with income and no expenses has no top category. Naming one -
    // "Other", with an empty amount and 0.0% of nothing under it - is the
    // screen inventing a figure, which is the shape D-028 forbids. The slide
    // states the absence instead, in the words the splurge slide already uses
    // for the same month.
    final nothingSpent = readsAsNothing(data.totalOutflow);

    // Render SingleChildScrollView layout container.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: catColor, width: 2),
            ),
            child: Icon(
              Icons.pie_chart_outline_rounded,
              size: 44,
              color: catColor,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.wrapped_topCategoryTitle,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Text(
              nothingSpent
                  ? l10n.wrapped_noTopCategory
                  : l10n.wrapped_topCategorySub(catName),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.start,
            ),
          ),
          const SizedBox(height: 36),
          if (!nothingSpent)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: catColor.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                EmberMoney(
                  formatAmount(data.topCategoryAmount),
                  size: 32,
                  weight: FontWeight.w900,
                  color: catColor,
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (data.topCategoryPercent / 100).clamp(0.0, 1.0),
                    minHeight: 10,
                    backgroundColor: cs.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(catColor),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    l10n.wrapped_topCategoryShare(Numerals.percent(
                        data.topCategoryPercent, decimals: 1)),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: catColor,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Slide 3: Biggest Splurge ────────────────────────────────────────────────
class _BiggestSplurgeSlide extends StatelessWidget {
  final ExpensyWrappedData data;
  final String monthName;
  final String Function(double) formatAmount;

  const _BiggestSplurgeSlide({
    required this.data,
    required this.monthName,
    required this.formatAmount,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    final splurge = data.biggestSplurge;
    final cat = (splurge != null && splurge.categoryId.isNotEmpty)
        ? app.categoryById(splurge.categoryId)
        : null;

    // A splurge is not simply the largest expense: in a month of five similar
    // expenses the largest is one of five, and calling it a splurge says
    // something about the month that the month does not say. The line is twice
    // the month's average expense, and the slide prints that line under its
    // title, so the claim can be checked against the record instead of taken on
    // trust. A month with expenses and no expense over the line gets its own
    // words, and a month with no expenses at all gets different ones again.
    final hasExpenses = splurge != null && data.expenseCount > 0;
    final averageExpense =
        data.expenseCount > 0 ? data.totalOutflow / data.expenseCount : 0.0;
    final isSplurge = hasExpenses &&
        averageExpense > 0 &&
        data.biggestSplurgeAmount >= averageExpense * 2;

    final String title;
    final String subtitle;
    if (!hasExpenses) {
      title = l10n.wrapped_nothingWentOutTitle;
      subtitle = l10n.wrapped_noSplurge;
    } else if (!isSplurge) {
      title = l10n.wrapped_nothingStoodOutTitle;
      subtitle = l10n.wrapped_nothingStoodOutSub;
    } else {
      title = l10n.wrapped_biggestSplurgeTitle;
      subtitle = l10n.wrapped_biggestSplurgeSub;
    }

    // Render SingleChildScrollView layout container.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: kWarningColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.local_fire_department_rounded,
                size: 44, color: kWarningColor),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.start,
            ),
          ),
          const SizedBox(height: 36),
          if (hasExpenses)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: kWarningColor.withValues(alpha: 0.4)),
              ),
              child: Column(
                children: [
                  Text(
                    splurge.description.isNotEmpty
                        ? splurge.description
                        : (cat != null
                            ? app.localizedCategoryName(cat, l10n)
                            : l10n.insights_other),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  EmberMoney(
                    formatAmount(data.biggestSplurgeAmount),
                    size: 34,
                    weight: FontWeight.w900,
                    color: kWarningColor,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${AppDate('EEEE, MMM d').format(splurge.date)} • ${cat != null ? app.localizedCategoryName(cat, l10n) : l10n.insights_other}',
                    style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            )
        ],
      ),
    );
  }
}

// ── Slide 4: Hero Habit (Zero-Spend Days) ────────────────────────────────────
class _HeroHabitSlide extends StatelessWidget {
  final ExpensyWrappedData data;
  final String monthName;

  const _HeroHabitSlide({
    required this.data,
    required this.monthName,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    // Render SingleChildScrollView layout container.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: kSuccessColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: kSuccessColor, width: 2),
            ),
            child: const Icon(Icons.calendar_month_rounded,
                size: 48, color: kSuccessColor),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.wrapped_heroHabitTitle,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            textAlign: TextAlign.center,
          ),
          // The count is said once, in the card below: a line here repeating
          // it made the slide say the same number three times.
          const SizedBox(height: 36),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                  color: kSuccessColor.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Text(
                  Numerals.count(data.zeroSpendDays),
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    color: kSuccessColor,
                  ),
                ),
                Text(
                  l10n.wrapped_zeroSpendOfDays(
                      data.totalDaysInMonth,
                      Numerals.count(data.totalDaysInMonth)),
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (data.zeroSpendDays / data.totalDaysInMonth)
                        .clamp(0.0, 1.0),
                    minHeight: 10,
                    backgroundColor: cs.surfaceContainerHighest,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(kSuccessColor),
                  ),
                ),
                // The slide states the habit and its number; the sentence that
                // used to sit here only said the number again, and the praise
                // it carried is not the slide's to give. A month spent on every
                // day still needs words, because then there is no number to
                // state.
                //
                // So the sentence is not the slide's only statement of this: a
                // month with one zero-spend day or more is stated twice above
                // it - the title names the count and the card under it carries
                // the number and the fraction - and this branch adds words only
                // where there is no number to carry them. Nothing is missing on
                // the other months; the same fact is stated once, in figures.
                if (data.zeroSpendDays == 0) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      l10n.wrapped_noZeroSpendDay,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: cs.onSurface.withValues(alpha: 0.8),
                        height: 1.4,
                      ),
                      textAlign: TextAlign.start,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Slide 5: Receipt Summary Card ───────────────────────────────────────────
class _ReceiptSummarySlide extends StatelessWidget {
  final ExpensyWrappedData data;
  final String monthName;
  final bool obscureAmounts;
  final VoidCallback onToggleObscure;
  final VoidCallback onReplay;
  final String Function(double) formatAmount;

  const _ReceiptSummarySlide({
    required this.data,
    required this.monthName,
    required this.obscureAmounts,
    required this.onToggleObscure,
    required this.onReplay,
    required this.formatAmount,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    // The receipt reads its own two figures the way the first slide does, so
    // the same month cannot be called saved on one slide and a rate on the
    // other.
    final net = data.netSaved;
    final rate = data.totalInflow > 0 ? (net / data.totalInflow) * 100 : 0.0;

    final cat = data.topCategoryId != null
        ? app.categoryById(data.topCategoryId!)
        : null;
    final catName = cat != null
        ? app.localizedCategoryName(cat, l10n)
        : l10n.insights_other;

    // Render SingleChildScrollView layout container.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 32),
      child: Column(
        children: [
          // ── Receipt Card ─────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: cs.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      // The app's own name, from the app's own words: this
                      // receipt kept the name of the app it replaced.
                      l10n.appTitle,
                      style: TextStyle(
                        fontSize: 14,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w900,
                        color: cs.primary,
                      ),
                    ),
                    Text(
                      monthName.toUpperCase(),
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.wrapped_receiptTitle,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(color: cs.outlineVariant, thickness: 1),
                const SizedBox(height: 12),
                _ReceiptRow(
                  label: l10n.wrapped_totalInflow,
                  value: formatAmount(data.totalInflow),
                  valueColor: kSuccessColor,
                ),
                const SizedBox(height: 10),
                _ReceiptRow(
                  label: l10n.wrapped_totalOutflow,
                  value: formatAmount(data.totalOutflow),
                  valueColor: kDangerColor,
                ),
                const SizedBox(height: 10),
                _ReceiptRow(
                  label: net >= 0
                      ? l10n.wrapped_netSavings
                      : l10n.wrapped_netLoss,
                  value: formatAmount(net),
                  valueColor: cs.primary,
                ),
                // The same rule as the first slide: a month that overspent has
                // no saving rate, and a month with no income has no rate at
                // all, so the row is not printed as a zero.
                if (data.totalInflow > 0) ...[
                  const SizedBox(height: 10),
                  _ReceiptRow(
                    label: net >= 0
                        ? l10n.wrapped_savingsRateLabel
                        : l10n.wrapped_overspendLabel,
                    value: Numerals.percent(rate.abs(), decimals: 1),
                  ),
                ],
                const SizedBox(height: 10),
                _ReceiptRow(
                  label: l10n.wrapped_topCategoryLabel,
                  // "Other (Nothing)" was the receipt naming a category the
                  // month does not have, with the absence word in brackets
                  // where an amount goes.
                  value: readsAsNothing(data.totalOutflow)
                      ? l10n.shared_widgets_none
                      : '$catName (${formatAmount(data.topCategoryAmount)})',
                ),
                const SizedBox(height: 10),
                _ReceiptRow(
                  label: l10n.wrapped_zeroSpendDaysLabel,
                  value:
                      '${Numerals.count(data.zeroSpendDays)} / ${Numerals.count(data.totalDaysInMonth)}',
                ),
                // The tagline that stood here said nothing about the month.
                // A receipt ends where its figures end.
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Controls ─────────────────────────────────────────────────────
          ActionChip(
            avatar: Icon(
              obscureAmounts
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
              size: 18,
            ),
            label: Text(
              obscureAmounts
                  ? l10n.wrapped_showToggle
                  : l10n.wrapped_obscureToggle,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            onPressed: onToggleObscure,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onReplay,
            icon: const Icon(Icons.replay_rounded),
            label: Text(l10n.wrapped_replay),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── class _ReceiptRow ──────────────────────────────────────────────────────────
// Encapsulates UI state and rendering logic for _ReceiptRow.
class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _ReceiptRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  // Builds the widget subtree using theme-adaptive colors and localization.
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: cs.onSurface.withValues(alpha: 0.7),
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: valueColor ?? cs.onSurface,
          ),
        ),
      ],
    );
  }
}
