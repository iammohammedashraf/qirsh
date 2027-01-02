import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reconcile fixes a stale card balance and adds only its own row',
      () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    final app = AppProvider();
    final card = Account(
        id: 'cardx',
        name: 'Card',
        type: 'credit',
        balance: -54,
        creditLimit: 5000,
        colorValue: 0xFF2E7D32,
        currency: 'EGP');
    await app.addAccount(card);
    var p = app.accountReconcilePreview(app.accountById('cardx')!);
    expect(p.computed, 0);
    expect(p.current, -54);
    final txBefore = app.transactions.length;
    await app.reconcileAccountBalance('cardx');
    expect(app.accountById('cardx')!.balance, closeTo(0, 0.001));
    // The reconcile writes one row of its own, a balance correction, and
    // moves nothing else: no income, no expense, no second balance move.
    expect(app.transactions.length, txBefore + 1);
    final row = app.transactions.singleWhere((t) => t.isCorrection);
    expect(row.amount, closeTo(54, 0.001));
    expect(row.accountId, 'cardx');
    expect(row.isCorrectionDeposit, isTrue);
    await db.close();
  });

  test('the second apply finds nothing to change: a correction is not in the sum',
      () async {
    // His card, his loop: each apply wrote a correction, the correction went
    // into the "transactions say" figure, and the next dialog therefore asked
    // for another change. Three applies, three corrections, a card face that
    // never moved.
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    final app = AppProvider();
    await app.addAccount(Account(
        id: 'debitx',
        name: 'Debit',
        type: 'debit',
        balance: -100,
        colorValue: 0xFF1E88E5,
        currency: 'EGP'));
    await app.addTransaction(AppTransaction(
        id: 'tx_a',
        type: 'expense',
        amount: 30,
        description: 'A',
        accountId: 'debitx',
        categoryId: 'cw_food_grocery',
        date: DateTime(2026, 12, 20),
        currency: 'EGP'));

    final first = app.accountReconcilePreview(app.accountById('debitx')!);
    expect(first.computed, closeTo(-30, 0.01));
    // addTransaction moved the stored balance too: -100, then -30 for the row.
    expect(first.current, closeTo(-130, 0.01));

    await app.reconcileAccountBalance('debitx');
    expect(app.accountById('debitx')!.balance, closeTo(-30, 0.01),
        reason: 'the stored balance was not set to what the transactions say');

    final second = app.accountReconcilePreview(app.accountById('debitx')!);
    expect(second.computed, closeTo(first.computed, 0.01),
        reason: 'the correction it just wrote went into the sum, so the figure '
            'it is compared against moved with it');
    expect(second.current - second.computed, closeTo(0, 0.01),
        reason: 'the dialog would still offer a change, so it never converges');

    // And applying again changes nothing at all: no second correction row.
    final rowsBefore = app.transactions.length;
    await app.reconcileAccountBalance('debitx');
    expect(app.transactions.length, rowsBefore,
        reason: 'a second apply wrote another correction');
    await db.close();
  });
}
