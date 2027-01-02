// The card on Home that answers "how much did my money change".
//
// Net worth is a balance, not a movement, so it stays the headline with the
// period's change under it. The rows beneath say what moved: in, out, net, and
// spending beside them rather than folded into "out" - a withdrawal, a transfer
// and an instalment are out without being spending.
//
// The test is the arithmetic: a period holding a transfer, a withdrawal and an
// instalment must give the same three figures the account ledger's own
// "money in/out" chip gives, because two answers to one question is worse than
// one wrong answer.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:expensy/l10n/app_localizations_en.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/aggregations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/utils/account_ledger.dart';
import 'package:expensy/widgets/home/net_worth_card.dart';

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
      balance: 20000,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addAccount(Account(
      id: 'acc_cash',
      name: 'Cash',
      type: 'cash',
      balance: 1000,
      currency: 'EGP',
      colorValue: 0xFF43A047));
  await app.addCategory(AppCategory(
      id: 'cat_food',
      name: 'Food',
      nameAr: 'طعام',
      type: 'expense',
      colorValue: 0xFFFFA726));

  final day = DateTime(2027, 1, 2, 12);
  // Spending, a withdrawal, a deposit, a transfer, and an instalment.
  await app.addTransaction(AppTransaction(
      id: 'tx_spend',
      type: 'expense',
      amount: 200,
      description: 'Groceries',
      accountId: 'acc_bank',
      categoryId: 'cat_food',
      date: day));
  await app.addTransaction(AppTransaction(
      id: 'tx_withdraw',
      type: 'expense',
      amount: 100,
      description: 'ATM',
      accountId: 'acc_bank',
      categoryId: 'sys_withdraw',
      date: day));
  await app.addTransaction(AppTransaction(
      id: 'tx_deposit',
      type: 'income',
      amount: 50,
      description: 'Deposit',
      accountId: 'acc_bank',
      categoryId: 'sys_deposit',
      date: day));
  await app.addTransfer(
      fromId: 'acc_bank', toId: 'acc_cash', fromAmount: 300, date: day);
  await app.addRecurring(RecurringPayment(
    id: 'plan_phone',
    name: 'iPhone 17',
    accountId: 'acc_bank',
    categoryId: 'cw_fin_taqseet',
    amount: 1000,
    freqVal: 1,
    freqUnit: 'months',
    startDate: DateTime(2027, 1, 2),
    nextDate: DateTime(2027, 1, 2),
    endDate: DateTime(2027, 6, 2),
    recurringType: 'installment',
  ));
  await app.load();
  await app.markRecurringPaid(
      app.recurring.firstWhere((r) => r.id == 'plan_phone'));
  return app;
}

Widget _app(AppProvider app, String lang) => RepaintBoundary(
      key: shotKey,
      child: ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(),
          home: const Scaffold(body: SafeArea(child: NetWorthCard())),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the card\'s figures are the ledger chips\' figures', () async {
    final app = await _seed('en');
    final movement = FinancialAggregations.movementTotals(app.transactions,
        convert: app.convertToMain);

    // The same set, summed through the ledger's own predicate rather than
    // through the function under test.
    var into = 0.0;
    var out = 0.0;
    for (final t in app.transactions) {
      if (!ledgerTxMatches(t, 'dw')) continue;
      if (t.type == 'income') {
        into += t.amount;
      } else {
        out += t.amount;
      }
    }
    expect(movement.inMoney, closeTo(into, 0.005));
    expect(movement.outMoney, closeTo(out, 0.005));
    expect(movement.net, closeTo(into - out, 0.005));

    // The pieces this period was built from: a transfer cancels itself, a
    // withdrawal is out without being spending, and the instalment is out
    // without being spending either.
    expect(movement.outMoney, greaterThanOrEqualTo(1400),
        reason: 'withdrawal 100 + transfer 300 + instalment 1000');
    final totals = FinancialAggregations.periodTotals(app.transactions,
        convert: (a, c) => a);
    expect(totals.expense, closeTo(200, 0.005),
        reason: 'only the groceries are spending');
  });

  for (final lang in const ['ar', 'en']) {
    testWidgets('the overview card, $lang', (tester) async {
      useFrameLocale(lang);
      addTearDown(clearFrameLocale);
      await loadTestFonts();
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final app = await _seed(lang);
      await tester.pumpWidget(_app(app, lang));
      await settle(tester);

      final l10n = lang == 'ar' ? AppLocalizationsAr() : AppLocalizationsEn();
      expect(find.text(l10n.home_moneyIn), findsOneWidget);
      expect(find.text(l10n.home_moneyOut), findsOneWidget);
      expect(find.text(l10n.home_netMovement), findsOneWidget);
      expect(find.text(l10n.home_spending), findsOneWidget);

      await captureFrame(tester, 'home-overview-1-$lang');
    });
  }
}
