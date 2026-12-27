// The day sheet's figure against the rows it prints, in both languages.
//
// The sheet's own definition, from its doc comment: the figure at the top is
// the day's spending, counting every transaction once - a movement between his
// own accounts is not spending, and a fee is counted inside the payment that
// carried it. So a day carrying an expense of 250 with a fee of 10, a transfer
// of 500 with a fee of 5, and an income of 100 reads 265: 250 + 10 + 5. The
// transfer's principal and the income are drawn as rows and are not spending.
//
// A figure that is not the sum of what the sheet lists, under that definition,
// is the bug this test exists to catch.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/forecast.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/position_sheets.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

/// The day every row is placed on. Fixed, because the sheet is asked for this
/// day by name: a row seeded relative to now would be on a different day from
/// the one the test opens.
final DateTime day = DateTime(2026, 12, 20);

Future<AppProvider> _seedDay() async {
  final app = await seedPublishLedger(homeExtras: false);

  // An expense that carried a fee of its own.
  await app.addTransaction(
    AppTransaction(
      id: 'tx_exp',
      type: 'expense',
      amount: 250,
      description: 'Groceries',
      accountId: 'acc_cib',
      categoryId: 'cat_food',
      date: day.add(const Duration(hours: 10)),
    ),
    feeAmount: 10,
    feeAccountId: 'acc_cib',
  );

  // A movement between two of his own accounts, with its fee.
  await app.addTransfer(
    fromId: 'acc_cib',
    toId: 'acc_cash',
    fromAmount: 500,
    note: 'Cash top-up',
    date: day.add(const Duration(hours: 11)),
    feeAmount: 5,
    feeAccountId: 'acc_cib',
  );

  // Money in, which is not spending.
  await app.addTransaction(AppTransaction(
    id: 'tx_inc',
    type: 'income',
    amount: 100,
    description: 'Refund',
    accountId: 'acc_cib',
    categoryId: 'cat_salary',
    date: day.add(const Duration(hours: 12)),
  ));

  return app;
}

Future<void> _checkDay(WidgetTester tester,
    {required String lang, required Locale locale}) async {
  await initializeDateFormatting(lang);
  ServiceLocalizations.setLanguageCode(lang);
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final app = await _seedDay();
  final cur = app.settings.currency;

  await tester.pumpWidget(
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        theme: testTheme(surface: TestSurface.light),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () =>
                    showDaySheet(ctx, day: day, items: const <ForecastItem>[]),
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

  final l10n = await AppLocalizations.delegate.load(locale);

  // The rows the sheet prints, so a figure is read against them and not alone.
  expect(find.text(formatAmount(250, cur)), findsOneWidget,
      reason: 'the expense row');
  expect(find.text(formatAmount(500, cur)), findsOneWidget,
      reason: 'the transfer row, drawn once');
  expect(find.text(formatAmount(100, cur)), findsOneWidget,
      reason: 'the income row');
  expect(find.text(l10n.transactions_feeTag(formatAmount(10, cur))),
      findsOneWidget,
      reason: 'the expense carries its fee');
  expect(find.text(l10n.transactions_feeTag(formatAmount(5, cur))),
      findsOneWidget,
      reason: 'the transfer carries its fee');

  // The figure: 250 + 10 + 5.
  expect(find.text(l10n.position_spent), findsOneWidget);
  expect(find.text(formatAmount(265, cur)), findsOneWidget,
      reason: 'the day figure is the expense, its fee and the transfer fee');
  expect(find.text(formatAmount(765, cur)), findsNothing,
      reason: 'the transfer principal and the income are not spending');
}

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

  testWidgets('a day figure is the sum of the rows it lists (en)',
      (tester) => _checkDay(tester, lang: 'en', locale: const Locale('en')));

  testWidgets('a day figure is the sum of the rows it lists (ar)',
      (tester) => _checkDay(tester, lang: 'ar', locale: const Locale('ar')));
}
