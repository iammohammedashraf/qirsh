// The figure the budgets card prints is the pacing's figure.
//
// The card used to print what was left after spending and call that available,
// while the pacing computed a few lines away on the same card already treated
// the bills still to come as spent. Two figures on one card, one of them
// promising money that was not his. Now both read `budgetPacing`, and the bills
// it took out are named beside the number so the figure is not a promise the
// rest of the card does not keep.
import 'dart:convert';

import 'package:clock/clock.dart';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/budget_screen.dart';
import 'package:expensy/theme/app_theme.dart';

import 'support/capture.dart';
import 'support/pinned_day.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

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

  for (final tag in const ['en', 'ar']) {
    pinnedTestWidgets('the card prints the pacing figure, with the bills named ($tag)',
        (tester) async {
      await loadTestFonts();
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': tag}),
      });
      final app = await seedPublishLedger();
      final now = clock.now();
      final monthStart = DateTime(now.year, now.month, 1);
      final monthEnd = DateTime(now.year, now.month + 1, 1);

      // A category the ledger really spent in this month, so the card is drawn
      // against money that exists.
      final monthExpenses = app.transactions
          .where((t) =>
              t.type == 'expense' &&
              !t.date.isBefore(monthStart) &&
              t.date.isBefore(monthEnd))
          .toList();
      expect(monthExpenses, isNotEmpty);
      final catId = monthExpenses.first.categoryId;
      final spent = monthExpenses
          .where((t) => t.categoryId == catId)
          .fold(0.0, (s, t) => s + t.amount);
      const allowance = 3000.0;
      expect(spent, lessThan(allowance),
          reason: 'the fixture budget has to be able to cover what was spent');

      await app.addBudget(Budget(
        id: 'b_spendable',
        categoryId: catId,
        amount: allowance,
        period: 'monthly',
        createdAt: monthStart,
      ));
      // A bill in the same family, still to be taken before the month ends.
      await app.addRecurring(RecurringPayment(
        id: 'r_bill',
        name: 'Internet',
        accountId: app.accounts.first.id,
        categoryId: catId,
        amount: 450,
        paymentType: 'expense',
        freqVal: 1,
        freqUnit: 'months',
        startDate: monthStart,
        nextDate: DateTime(now.year, now.month + 1, 0),
      ));
      await app.load();

      await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(tag),
          theme: testTheme(),
          home: const Scaffold(body: BudgetScreen()),
        ),
      ));
      await settle(tester, steps: 14);

      final cur = app.settings.currency;
      final l10n = await AppLocalizations.delegate.load(Locale(tag));
      final budget = app.budgets.firstWhere((b) => b.id == 'b_spendable');
      final pacing = app.budgetPacing(budget, now);

      // The bill is real and still to come, so the two figures differ - the
      // case that used to print one number and pace against another.
      expect(pacing.committed, greaterThan(0));
      expect(pacing.spendable, lessThan(pacing.remainingAmount));

      final lines = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .where((d) => d.isNotEmpty)
          .toList();

      // The card's figure is the pacing's, and the bills it took out are named.
      final expected = l10n.budget_leftAfterBills(
          formatAmount(pacing.spendable, cur), formatAmount(pacing.committed, cur));
      expect(lines, contains(expected),
          reason: 'the card prints the pacing figure with its bills: $lines');

      // And not the old one: the allowance minus spent, promising the bill back.
      final old = l10n.budget_leftAmount(formatAmount(allowance - spent, cur));
      expect(lines, isNot(contains(old)),
          reason: 'the card no longer prints money the bills have spoken for');
    });
  }
}
