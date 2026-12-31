// The 30-day card and the list it opens, against each other.
//
// The card (`_NextBand`) prints `partitionDue(due).total`, which by its own doc
// comment counts the four commitments he has to meet - bills, instalments,
// loans, money owed to a person - and leaves savings, gam3ya and money coming
// in out of the figure. The sheet the card opens (`showForwardListSheet`) is
// handed the same `due` list and headlines the sum of every line in it.
//
// One figure for one window, from one function. `countsAsDue` decides what is
// due; `partitionDue` totals with it and the sheet groups with it, so the card
// and the list it opens read the same number and cannot drift apart again. The
// lines that are not due - a savings goal, money coming in - are still listed,
// each group with its own figure, and are not added into what he owes.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/providers/forecast.dart';
import 'package:expensy/screens/position_sheets.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/position_parts.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

/// One month's due list: a bill, a savings goal, and the salary.
final DateTime _d = DateTime(2026, 12, 22);
final List<ForecastItem> _due = [
  ForecastItem(
    label: 'Internet',
    date: _d,
    amount: 1000,
    kind: ForecastItemKind.recurring,
    source: ForecastSource.recurring,
  ),
  ForecastItem(
    label: 'Emergency fund',
    date: _d,
    amount: 300,
    kind: ForecastItemKind.savings,
    source: ForecastSource.savings,
  ),
  ForecastItem(
    label: 'Salary',
    date: _d,
    amount: 2000,
    kind: ForecastItemKind.income,
    source: ForecastSource.recurring,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  test('the due figure counts commitments only, and both readers agree', () {
    final parts = partitionDue(_due);
    final dueTotal = _due.where(countsAsDue).fold<double>(0, (a, i) => a + i.amount);
    final listTotal = _due.fold<double>(0, (a, i) => a + i.amount);

    // The bill is due; the savings goal and the salary are not.
    expect(_due.where(countsAsDue).map((i) => i.label).toList(), ['Internet']);
    expect(parts.total, 1000);
    // One definition, two readers: the figure and the rows it sums agree.
    expect(dueTotal, parts.total);
    // What the sheet lists in total still holds the gap, named and visible.
    expect(listTotal, 3300);
    expect(listTotal - parts.total, 2300);
  });

  testWidgets('the sheet opened from the card headlines the sum of every line',
      (tester) async {
    await initializeDateFormatting('en');
    ServiceLocalizations.setLanguageCode('en');
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await seedPublishLedger(homeExtras: false);
    final cur = app.settings.currency;
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: testTheme(surface: TestSurface.light),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showForwardListSheet(
                    ctx,
                    title: l10n.position_due30(
                        formatAmount(partitionDue(_due).total, cur), 30,
                        Numerals.count(30)),
                    items: _due,
                    currency: cur,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final cardFigure = partitionDue(_due).total;

    // The card's figure is in the sheet's title...
    expect(
        find.text(l10n.position_due30(
            formatAmount(cardFigure, cur), 30, Numerals.count(30))),
        findsOneWidget);

    // ...and it is the sheet's own headline, labelled, not the sum of every
    // line it was handed.
    expect(find.text(l10n.position_committed), findsOneWidget);
    // Twice: the headline, and the bill row that makes it up.
    expect(find.text(formatAmount(1000, cur)), findsNWidgets(2),
        reason: 'the headline is the card figure: the bill alone');
    expect(find.text(formatAmount(3300, cur)), findsNothing,
        reason: 'a salary is not money due');

    // The lines that are not due keep their own heading and their own figure.
    expect(find.text('${l10n.accounts_savings} · ${formatAmount(300, cur)}'),
        findsOneWidget);
    expect(find.text('${l10n.home_income} · ${formatAmount(2000, cur)}'),
        findsOneWidget);
    expect(find.text(formatAmount(2000, cur)), findsOneWidget,
        reason: 'the salary is still shown, under its own heading');
  });
}
