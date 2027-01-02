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

  test('the reconcile takes his figure and settles in one apply', () async {
    // The target is the balance he has, not the sum of the ledger: chasing the
    // sum wrote a correction, counted it in the figure it compared against,
    // and offered the same change again, for ever.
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

    final rowsBefore = app.transactions.length;
    final storedBefore = app.accountById('debitx')!.balance;
    // He types the balance he actually has.
    await app.reconcileToBalance('debitx', 4200);
    expect(app.accountById('debitx')!.balance, closeTo(4200, 0.01),
        reason: 'the stored balance is not the figure he typed');
    expect(app.transactions.length, rowsBefore + 1,
        reason: 'one apply wrote more than one row');
    final row = app.transactions.singleWhere((t) => t.isCorrection);
    expect(row.amount, closeTo(4200 - storedBefore, 0.01),
        reason: 'the correction is not the difference it wrote');

    // And nothing is left to change: applying the same figure again writes
    // nothing at all.
    final afterFirst = app.transactions.length;
    await app.reconcileToBalance('debitx', 4200);
    expect(app.transactions.length, afterFirst,
        reason: 'a second apply at the same figure wrote another correction');
    expect(app.accountById('debitx')!.balance, closeTo(4200, 0.01));
    await db.close();
  });
}
