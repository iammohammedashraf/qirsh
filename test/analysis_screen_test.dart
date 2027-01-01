// One Analysis screen, four tabs, one header and one empty state: this test
// checks the merge itself (the old screens are gone from the hub, the tabs
// render the real bodies, the figures come from recorded transactions) and the
// new entry points that came with it.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/analysis_screen.dart';
import 'package:expensy/screens/insights_screen.dart';
import 'package:expensy/screens/position_screen.dart';
import 'package:expensy/screens/more_screen.dart';
import 'package:expensy/screens/statistics_screen.dart';
import 'package:expensy/screens/transactions_screen.dart';
import 'package:expensy/screens/wrapped_screen.dart';
import 'package:expensy/screens/yearly_analysis_screen.dart';

import 'support/test_theme.dart';

AppProvider _seededProvider({bool withTransactions = true}) {
  final app = AppProvider();
  final now = DateTime.now();

  app.accounts.clear();
  app.accounts.addAll([
    Account(
      id: 'acc_cash',
      name: 'Cash',
      type: 'cash',
      balance: 4200,
      currency: 'EGP',
      colorValue: 0xFF43A047,
    ),
    Account(
      id: 'acc_bank',
      name: 'CIB',
      type: 'bank',
      balance: 18250,
      currency: 'EGP',
      colorValue: 0xFF1E88E5,
    ),
  ]);

  app.categories.clear();
  app.categories.addAll([
    AppCategory(
        id: 'cat_salary', name: 'Salary', type: 'income', colorValue: 0xFF2E7D32),
    AppCategory(
        id: 'cat_food', name: 'Food', type: 'expense', colorValue: 0xFFE65100),
    AppCategory(
        id: 'cat_home', name: 'Home', type: 'expense', colorValue: 0xFF6A1B9A),
  ]);

  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';

  app.transactions.clear();
  if (withTransactions) {
    // This month: 10,000 in, 2,500 out, so the savings rate is 75%.
    app.transactions.addAll([
      AppTransaction(
        id: 'tx_salary',
        type: 'income',
        amount: 10000,
        description: 'Salary',
        accountId: 'acc_bank',
        categoryId: 'cat_salary',
        date: DateTime(now.year, now.month, 1, 9),
        currency: 'EGP',
      ),
      AppTransaction(
        id: 'tx_food',
        type: 'expense',
        amount: 1500,
        description: 'Groceries',
        accountId: 'acc_cash',
        categoryId: 'cat_food',
        date: DateTime(now.year, now.month, 3, 13),
        currency: 'EGP',
      ),
      AppTransaction(
        id: 'tx_home',
        type: 'expense',
        amount: 1000,
        description: 'Rent top-up',
        accountId: 'acc_bank',
        categoryId: 'cat_home',
        date: DateTime(now.year, now.month, 5, 18),
        currency: 'EGP',
      ),
      // Last month, so the trend tabs have a second window to compare against.
      AppTransaction(
        id: 'tx_food_prev',
        type: 'expense',
        amount: 900,
        description: 'Groceries',
        accountId: 'acc_cash',
        categoryId: 'cat_food',
        date: DateTime(now.year, now.month - 1, 12, 11),
        currency: 'EGP',
      ),
    ]);
  }

  app.assets.clear();
  app.assets.add(AssetItem(
      id: 'asset_car', name: 'Car', value: 220000, currency: 'EGP'));

  return app;
}

Widget _wrap(AppProvider app, Widget child) => ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: child,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('the screen carries three of the four questions as tabs',
      (tester) async {
    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Analysis'), findsOneWidget);
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    expect(bar.tabs.length, 3);
    expect(find.text('This month'), findsOneWidget);
    expect(find.text('Year by year'), findsOneWidget);
    expect(find.text('Wrapped'), findsOneWidget);
    // Trends is the Past band's now, so the tab is gone from here.
    expect(find.text('Trends'), findsNothing);

    // The first tab is the month view, and it is the real Statistics body
    // drawn without a second header of its own.
    expect(find.byType(StatisticsScreen), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
  });

  testWidgets('this month answers with the four centre blocks', (tester) async {
    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    // Where he stands, what a day costs, the biggest single expense, and where
    // the month is heading. Each block states a figure and what it means.
    expect(find.text('This month vs last'), findsOneWidget);
    expect(find.text('A day costs'), findsOneWidget);
    expect(find.text('Biggest expense'), findsOneWidget);
    expect(find.text('Heading for'), findsOneWidget);

    // The four figure cards that used to sit here are not the centre any more.
    // Income and the savings rate are still on the tab, under the chart, with
    // their own lists; expenses is the subject of the whole screen and is not
    // repeated there.
    expect(find.text('Savings rate'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Expenses'), findsNothing);
  });

  testWidgets('a centre block opens the ledger on its own month',
      (tester) async {
    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('This month vs last'));
    await tester.pumpAndSettle();

    // The block's sentence is about the month on the bar, so the list behind it
    // has to be that month. Opened without a period it led to every expense
    // ever recorded, December included, which makes the figure and its list
    // disagree.
    final ledger =
        tester.widget<TransactionsScreen>(find.byType(TransactionsScreen));
    final from = ledger.initialFrom!;
    final to = ledger.initialTo!;
    expect(ledger.initialType, 'expense');
    expect(from.day, 1);
    expect(from.hour, 0);
    expect(to.hour, 23);
    expect(to.minute, 59);
    // One whole month and no more: the last instant of a month, and the first
    // instant of the next one after it.
    expect(DateTime(to.year, to.month, to.day + 1),
        DateTime(from.year, from.month + 1, 1));

    // And the list says what it is the list of, and how the block's figure was
    // made, so the two can be read against each other.
    expect(ledger.contextLabel, isNotNull);
    expect(ledger.contextNote, isNotNull);
  });

  testWidgets('the chart lists five categories and opens the rest',
      (tester) async {
    // A phone-tall canvas: the chart sits below the four blocks, and a button
    // that is off-screen cannot be tapped.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Seven spending categories, all recorded on the first day of this month so
    // the fixture cannot land in the future and drop out of the month.
    final app = AppProvider();
    final first = DateTime(DateTime.now().year, DateTime.now().month, 1);
    app.settings.currency = 'EGP';
    app.accounts = [
      Account(
          id: 'acc_cash',
          name: 'Cash',
          type: 'cash',
          balance: 0,
          currency: 'EGP',
          colorValue: 0xFF43A047),
    ];
    // Through the setter: the provider's own category index is rebuilt there,
    // and a chart that cannot name a category draws one unnamed row.
    app.categories = [
      for (var i = 0; i < 7; i++)
        AppCategory(
            id: 'cat_$i',
            name: 'Category $i',
            type: 'expense',
            colorValue: 0xFF102030 + i),
    ];
    for (var i = 0; i < 7; i++) {
      app.transactions.add(AppTransaction(
        id: 'tx_$i',
        type: 'expense',
        amount: 100.0 + i,
        description: 'Spend $i',
        accountId: 'acc_cash',
        categoryId: 'cat_$i',
        date: first,
        currency: 'EGP',
      ));
    }
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    // Collapsed, the chart names five categories and folds the rest into one
    // grey "Other" row, so every colour on the ring has a name under it.
    final legendRows = find.byType(LinearProgressIndicator);
    expect(legendRows, findsNWidgets(6));
    expect(find.text('Other'), findsOneWidget);
    final more = find.textContaining('more categor');
    expect(more, findsOneWidget);

    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(legendRows, findsNWidgets(7));
    expect(find.text('Other'), findsNothing);
    expect(find.textContaining('more categor'), findsNothing);
  });

  testWidgets('the figures the centre does not carry are still on the tab',
      (tester) async {
    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    // Income, net and the savings rate left the centre when the four blocks
    // took it. They are not deleted: they sit under the chart with their own
    // lists. Expenses is not repeated here - the screen is about it.
    await tester.scrollUntilVisible(find.text('More figures'), 240,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('More figures'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Net'), findsOneWidget);
    expect(find.text('Savings rate'), findsOneWidget);
  });

  testWidgets('a savings rate with no income says so in words', (tester) async {
    final app = _seededProvider(withTransactions: false);
    app.transactions.add(AppTransaction(
      id: 'tx_only_expense',
      type: 'expense',
      amount: 400,
      description: 'Fuel',
      accountId: 'acc_cash',
      categoryId: 'cat_food',
      date: DateTime(DateTime.now().year, DateTime.now().month, 1),
      currency: 'EGP',
    ));
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Savings rate'), 240,
        scrollable: find.byType(Scrollable).first);
    // A rate against nothing is not a rate: no percentage, a sentence.
    expect(find.text('no income recorded this month'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('trends moved to the Past band and still draws what it drew',
      (tester) async {
    // Tall enough that the Past band is built and its row is findable.
    tester.view.physicalSize = const Size(1200, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const PositionScreen()));
    // The Past band runs the same engine Insights ran, through compute() off
    // the main isolate, so pump in steps instead of settling.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // The band carries the row, and it is the only door to the old tab's body.
    expect(find.text('Trends'), findsOneWidget);
    // The row is built but sits below the fold: a tap at its centre would land
    // outside the screen and open nothing.
    await tester.ensureVisible(find.text('Trends'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Trends'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // The sheet draws the body Trends drew: the same screen, on the same
    // engine, opening on the shared period control.
    expect(find.byType(InsightsScreen), findsOneWidget);
    expect(find.text('Select Period'), findsOneWidget);
  });

  testWidgets('year tab and wrapped tab are the real screens, embedded',
      (tester) async {
    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Year by year'));
    await tester.pumpAndSettle();
    expect(find.byType(YearlyAnalysisScreen), findsOneWidget);

    await tester.tap(find.text('Wrapped'));
    await tester.pumpAndSettle();
    expect(find.byType(WrappedScreen), findsOneWidget);
    // Embedded, the story has no close button of its own: the tab is the way out.
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('one empty state covers every tab when nothing is recorded',
      (tester) async {
    final app = _seededProvider(withTransactions: false);
    await tester.pumpWidget(_wrap(app, const AnalysisScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Nothing to analyse yet'), findsOneWidget);
    expect(find.byType(TabBarView), findsNothing);
  });

  testWidgets('the More hub lists one Analysis card and nothing that reports it twice',
      (tester) async {
    // Tall enough for every card to be built: the hub is a lazy sliver grid.
    tester.view.physicalSize = const Size(1200, 5400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = _seededProvider();
    await tester.pumpWidget(_wrap(app, const MoreScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Analysis'), findsOneWidget);
    expect(find.text('Statistics'), findsNothing);
    expect(find.text('Insights'), findsNothing);
    expect(find.text('Yearly Analysis'), findsNothing);
    expect(find.text('Expensy Wrapped'), findsNothing);
    // The hub carries no counter any more: the header that read "N financial
    // tools & preferences" is gone with the gear, so the four names above and
    // the one Analysis card are the whole proof that nothing reports twice.
  });

}
