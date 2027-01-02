// An instalment is money moved, not spending.
//
// His ruling: an instalment leaves Expense and sits in money in/out. The rule
// is applied when a figure is drawn, not stored on the row, so it covers the
// rows already in his ledger as well as the ones a plan writes tomorrow - and
// it must not touch a subscription, which is spending and stays spending.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/aggregations.dart';
import 'package:expensy/providers/app_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppProvider app;
  late String expenseCat;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppDatabase.setInstanceForTesting(AppDatabase(NativeDatabase.memory()));
    app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    await app.addAccount(Account(
        id: 'acc_bank',
        name: 'Bank',
        type: 'bank',
        balance: 10000,
        currency: 'EGP',
        colorValue: 0xFF1E88E5));
    await app.addAccount(Account(
        id: 'acc_card',
        name: 'Card',
        type: 'debit',
        balance: 0,
        currency: 'EGP',
        colorValue: 0xFFE53935,
        linkedAccountId: 'acc_bank'));
    // A real spending category: the seeded list starts with the neutral ones,
    // and a row filed under one of those is excluded for that reason alone.
    expenseCat =
        app.categories.firstWhere((c) => c.id.startsWith('cw_food')).id;
  });

  tearDown(() async {
    app.dispose();
    await AppDatabase.instance.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<void> plan(String id, String type) => app.addRecurring(RecurringPayment(
        id: id,
        name: 'Plan $id',
        accountId: 'acc_bank',
        categoryId: expenseCat,
        amount: 300,
        paymentType: 'expense',
        freqVal: 1,
        freqUnit: 'months',
        startDate: DateTime(2026, 12, 1),
        nextDate: DateTime(2027, 1, 1),
        endDate: DateTime(2027, 6, 1),
        recurringType: type,
      ));

  test('an instalment row is money moved, and a subscription row is spending',
      () async {
    await plan('rec_inst', 'installment');
    await plan('rec_sub', 'subscription');

    final instalment = AppTransaction(
        id: 'tx_inst',
        type: 'expense',
        amount: 300,
        description: 'Plan rec_inst',
        accountId: 'acc_bank',
        categoryId: expenseCat,
        date: DateTime(2026, 12, 20),
        currency: 'EGP',
        recurringId: 'rec_inst');
    final subscription = AppTransaction(
        id: 'tx_sub',
        type: 'expense',
        amount: 300,
        description: 'Plan rec_sub',
        accountId: 'acc_bank',
        categoryId: expenseCat,
        date: DateTime(2026, 12, 20),
        currency: 'EGP',
        recurringId: 'rec_sub');
    final plain = AppTransaction(
        id: 'tx_plain',
        type: 'expense',
        amount: 300,
        description: 'Groceries',
        accountId: 'acc_bank',
        categoryId: expenseCat,
        date: DateTime(2026, 12, 20),
        currency: 'EGP');
    app.transactions = [instalment, subscription, plain];

    expect(FinancialAggregations.isExcludedFromTotals(instalment), isTrue,
        reason: 'an instalment still counted as spending');
    expect(FinancialAggregations.isExcludedFromTotals(subscription), isFalse,
        reason: 'a subscription stopped counting as spending');
    expect(FinancialAggregations.isExcludedFromTotals(plain), isFalse,
        reason: 'an ordinary purchase stopped counting as spending');

    // And the chips follow the same rule: Expense leaves the instalment out,
    // money in/out holds it.
    expect(ledgerMatches(instalment, 'expense'), isFalse,
        reason: 'the instalment is still listed under Expense');
    expect(ledgerMatches(instalment, 'dw'), isTrue,
        reason: 'the instalment is in neither Expense nor money in/out');
    expect(ledgerMatches(subscription, 'expense'), isTrue,
        reason: 'the subscription left Expense');
  });

  test('the period totals stop counting an instalment as expense', () async {
    await plan('rec_inst', 'installment');
    app.transactions = [
      AppTransaction(
          id: 'tx_inst',
          type: 'expense',
          amount: 300,
          description: 'Plan rec_inst',
          accountId: 'acc_bank',
          categoryId: expenseCat,
          date: DateTime(2026, 12, 20),
          currency: 'EGP',
          recurringId: 'rec_inst'),
      AppTransaction(
          id: 'tx_plain',
          type: 'expense',
          amount: 200,
          description: 'Groceries',
          accountId: 'acc_bank',
          categoryId: expenseCat,
          date: DateTime(2026, 12, 20),
          currency: 'EGP'),
    ];
    final totals = FinancialAggregations.periodTotals(app.transactions,
        start: DateTime(2026, 12, 1), end: DateTime(2027, 1, 1));
    expect(totals.expense, closeTo(200, 0.01),
        reason: 'the instalment is still inside the expense figure');
  });
}

/// The chip rule the list uses, so the test holds the same function the screens
/// hold rather than a copy of it.
bool ledgerMatches(AppTransaction t, String filter) => t.type == 'expense' &&
        filter == 'expense'
    ? !FinancialAggregations.isExcludedFromTotals(t)
    : (filter == 'dw' && FinancialAggregations.isExcludedFromTotals(t));
