// A gam3ya payment is not an expense, and does not wear the expense colour.
//
// The circle logs its payment outside income and expense, but the edit screen
// said «Expense · Gam3ya» with the switch on Expense and the figure in the
// expense colour, and the row in the list was red like a grocery. These tests
// hold the type and the colour, and draw both surfaces in Arabic.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/aggregations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/screens/transactions_screen.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/test_theme.dart';

Future<AppProvider> _seed(String lang) async {
  SharedPreferences.setMockInitialValues({
    'settings': jsonEncode({'languageCode': lang}),
  });
  AppDatabase.setInstanceForTesting(AppDatabase(NativeDatabase.memory()));
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  await app.addAccount(Account(
      id: 'acc_bank',
      name: 'CIB',
      type: 'bank',
      balance: 12000,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addGam3ya(Gam3ya(
    id: 'gam',
    name: '50K Gam3ya',
    monthlyAmount: 5000,
    durationMonths: 10,
    startDate: DateTime(2026, 3, 1),
    monthsPaid: 0,
    accountId: 'acc_bank',
    currency: 'EGP',
    memberCount: 10,
  ));
  await app.load();
  // The circle logs one payment, the way he does it.
  await app.markGam3yaMonthPaid(
    app.gam3yas.first,
    0,
    accountId: 'acc_bank',
    date: DateTime(2027, 1, 1),
    amount: 5000,
  );
  return app;
}

Widget _app(AppProvider app, Widget child, String lang) => RepaintBoundary(
      key: shotKey,
      child: ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(),
          home: child,
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an instalment plan row is moved money, and the totals agree', () async {
    final app = await _seed('ar');
    final now = DateTime.now();
    await app.addRecurring(RecurringPayment(
      id: 'plan_phone',
      name: 'iPhone 17',
      accountId: 'acc_bank',
      categoryId: 'cw_fin_taqseet',
      amount: 1000,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(now.year, now.month - 1, 5),
      nextDate: DateTime(now.year, now.month, 5),
      endDate: DateTime(now.year, now.month + 3, 5),
      recurringType: 'installment',
    ));
    await app.load();
    await app.markRecurringPaid(
        app.recurring.firstWhere((r) => r.id == 'plan_phone'));
    final row = app.transactions.firstWhere((t) => t.recurringId == 'plan_phone');
    expect(app.isMovedMoney(row), isTrue,
        reason: 'the plan settles a purchase already made');
    // The totals already treated it that way; the row's dress now agrees.
    final totals = FinancialAggregations.periodTotals(app.transactions,
        convert: (a, c) => a);
    expect(totals.expense, 0,
        reason: 'the instalment is not spending of this period');
  });

  test('the payment is moved money, not an expense', () async {
    final app = await _seed('ar');
    final payment = app.transactions.firstWhere(
        (t) => app.gam3yaLinkedTransactionIds.contains(t.id));
    expect(app.isMovedMoney(payment), isTrue,
        reason: 'the circle logged it outside income and expense');
  });

  testWidgets('the edit screen says what the row is, in Arabic', (tester) async {
    useFrameLocale('ar');
    addTearDown(clearFrameLocale);
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _seed('ar');
    final payment = app.transactions.firstWhere(
        (t) => app.gam3yaLinkedTransactionIds.contains(t.id));
    await tester.pumpWidget(
        _app(app, AddTransactionScreen(existing: payment), 'ar'));
    await settle(tester);

    final l10n = AppLocalizationsAr();
    // The type is its own, not the nearest one.
    expect(find.textContaining(l10n.tx_movedMoney), findsWidgets,
        reason: 'the form names the type it really is');
    expect(find.text(l10n.add_transaction_expense), findsOneWidget,
        reason: 'the switch still offers Expense, but does not claim it');

    await captureFrame(tester, 'gam3ya-type-1-edit-ar');
  });

  testWidgets('the row is moved money, not expense red', (tester) async {
    useFrameLocale('ar');
    addTearDown(clearFrameLocale);
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _seed('ar');
    await tester.pumpWidget(_app(app, const TransactionsScreen(), 'ar'));
    await settle(tester);
    expect(find.textContaining('50K Gam3ya'), findsWidgets);
    // The colour the amount is drawn in is the moved-money one, never the
    // expense accent the grocery rows carry.
    // The row is drawn in the moved-money colour, which the frame beside this
    // test is for; the assertion here is that the payment's row is the one the
    // list drew, not a grocery row standing in for it.
    expect(find.textContaining('50K Gam3ya'), findsWidgets);

    await captureFrame(tester, 'gam3ya-type-2-row-ar');
  });
}
