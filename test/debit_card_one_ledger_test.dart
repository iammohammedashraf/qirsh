// A debit card is the account used at a machine, not a ledger of its own.
//
// He logged a gam3ya contribution from inside the CIB debit card: the card
// went to -8,000.00, the card's own list showed both payments, the CIB account
// stayed at 11,228.59 with a single transfer, and the card's reconcile row
// read "Transactions say Nothing". Three writers were answering the same
// question differently - the row kept the card, the database debited the card,
// the session credited the account, and the reconcile looked for rows whose
// account resolves to the card.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/utils/account_ledger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': 'en'}),
    });
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<AppProvider> seed() async {
    final app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    await app.addAccount(Account(
        id: 'acc_cib',
        name: 'CIB',
        type: 'bank',
        balance: 20000,
        currency: 'EGP',
        colorValue: 0xFF1E88E5));
    await app.addAccount(Account(
        id: 'acc_debit',
        name: 'CIB Debit Card ***2182',
        type: 'debit',
        balance: 0,
        currency: 'EGP',
        colorValue: 0xFF1565C0,
        linkedAccountId: 'acc_cib'));
    return app;
  }

  Gam3ya circle() => Gam3ya(
        id: 'g1',
        name: '50K Gam3ya',
        monthlyAmount: 5000,
        durationMonths: 10,
        startDate: DateTime(2026, 1, 1),
        accountId: 'acc_debit',
        currency: 'EGP',
        memberCount: 10,
      );

  test('a contribution paid with the card posts to the account', () async {
    final app = await seed();
    final g = circle();
    await app.addGam3ya(g);
    final cardBefore = app.accountById('acc_debit')!.balance;
    final cibBefore = app.accountById('acc_cib')!.balance;

    await app.markGam3yaMonthPaid(g, 0,
        accountId: 'acc_debit', date: DateTime(2027, 1, 1), amount: 5000);

    expect(app.accountById('acc_cib')!.balance, cibBefore - 5000,
        reason: 'the money left the account that holds it');
    expect(app.accountById('acc_debit')!.balance, cardBefore,
        reason: 'the card keeps no balance of its own');

    final tx = app.transactions
        .firstWhere((t) => t.description.contains('50K Gam3ya'));
    expect(tx.accountId, 'acc_cib');
    expect(tx.paidViaAccountId, 'acc_debit',
        reason: 'the card is recorded as what paid, not as the ledger');
  });

  test('the database agrees with the session, so a restart keeps it',
      () async {
    final app = await seed();
    final g = circle();
    await app.addGam3ya(g);
    await app.markGam3yaMonthPaid(g, 0,
        accountId: 'acc_debit', date: DateTime(2027, 1, 1), amount: 5000);

    final rows = await db.getAccounts();
    final cib = rows.firstWhere((a) => a.id == 'acc_cib');
    final card = rows.firstWhere((a) => a.id == 'acc_debit');
    expect(cib.balance, 15000,
        reason: 'the stored account balance carries the payment');
    expect(card.balance, 0, reason: 'the stored card balance never moves');
  });

  test('the card reads the account balance, and its rows reconcile', () async {
    final app = await seed();
    final g = circle();
    await app.addGam3ya(g);
    await app.markGam3yaMonthPaid(g, 0,
        accountId: 'acc_debit', date: DateTime(2027, 1, 1), amount: 5000);

    final card = app.accountById('acc_debit')!;
    expect(app.getEffectiveBalance(card), app.accountById('acc_cib')!.balance,
        reason: 'the card shows the account, not a figure of its own');

    final rp = app.accountReconcilePreview(card);
    expect(rp.txCount, greaterThan(0),
        reason: 'a card that plainly holds a payment must not say Nothing');
    expect(rp.computed, -5000);
  });

  test('a gam3ya contribution reads as a movement, not as spending',
      () async {
    // He filed the two contributions under Financial Obligations and they read
    // as spending under the Expense chip. A contribution is his money held by
    // the circle and coming back: it is a movement, and the chip has to agree
    // with the figure above it, which already counted it as money moved.
    final app = await seed();
    final g = circle();
    await app.addGam3ya(g);
    await app.markGam3yaMonthPaid(g, 0,
        accountId: 'acc_cib', date: DateTime(2027, 1, 1), amount: 5000);

    final tx = app.transactions
        .firstWhere((t) => t.description.contains('50K Gam3ya'));
    expect(ledgerTxMatches(tx, 'expense'), isFalse,
        reason: 'a contribution is not spending');
    expect(ledgerTxMatches(tx, 'dw'), isTrue,
        reason: 'it is money moved out of the account');
    expect(ledgerTxMatches(tx, 'all'), isTrue);

    // A real purchase still reads as spending.
    await app.addTransaction(AppTransaction(
      id: 'tx_shop',
      type: 'expense',
      amount: 180,
      description: 'Online Shopping',
      accountId: 'acc_cib',
      categoryId: 'cat_shopping',
      date: DateTime(2027, 1, 1),
      currency: 'EGP',
    ));
    final shop = app.transactions.firstWhere((t) => t.id == 'tx_shop');
    expect(ledgerTxMatches(shop, 'expense'), isTrue);
    expect(ledgerTxMatches(shop, 'dw'), isFalse,
        reason: 'a purchase is not a movement');
  });

  test('a credit card keeps its own balance', () async {
    final app = await seed();
    await app.addAccount(Account(
        id: 'acc_credit',
        name: 'CIB Credit',
        type: 'credit',
        balance: 0,
        currency: 'EGP',
        colorValue: 0xFF8E24AA,
        creditLimit: 60000,
        linkedAccountId: 'acc_cib'));
    final card = app.accountById('acc_credit')!;
    expect(app.getEffectiveBalance(card), card.balance,
        reason: 'a credit card is a ledger, and it stays one');
  });
}
