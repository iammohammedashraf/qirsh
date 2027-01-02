// The debit-card repair runs itself on the first open that finds work.
//
// He asked for the repair without a screen to approve it: the card and its
// account are one pot of money, and an app that leaves the card holding its own
// copy of the balance is an app showing two figures for one account. So the
// first open that finds rows still filed under a card moves them, folds the
// card's figure into the account, writes one line in the activity log, and
// marks the run. A second open does nothing.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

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

  test('the first open moves the card rows and folds its figure, once',
      () async {
    // What an older build left behind: the row filed on the card, and the
    // card carrying its own copy of the money.
    final seed = AppProvider();
    await seed.load();
    seed.settings.currency = 'EGP';
    await seed.addAccount(Account(
        id: 'acc_bank',
        name: 'Bank',
        type: 'bank',
        balance: 1000,
        currency: 'EGP',
        colorValue: 0xFF1E88E5));
    await seed.addAccount(Account(
        id: 'acc_card',
        name: 'Debit card ***0000',
        type: 'debit',
        balance: 0,
        currency: 'EGP',
        colorValue: 0xFF1565C0,
        linkedAccountId: 'acc_bank'));
    await seed.addTransaction(AppTransaction(
        id: 'tx_card',
        type: 'expense',
        amount: 100,
        description: 'Groceries',
        accountId: 'acc_card',
        categoryId: 'cw_food_grocery',
        date: DateTime(2026, 12, 20),
        currency: 'EGP'));
    // What the old build left: the row filed on the card, the debit on the
    // card's own figure, and the account that holds the money untouched.
    await db.customUpdate(
      "UPDATE transactions SET account_id = 'acc_card' WHERE id = 'tx_card'",
      updates: {db.transactions},
    );
    await db.customUpdate(
      "UPDATE accounts SET balance = 1000 WHERE id = 'acc_bank'",
      updates: {db.accounts},
    );
    await db.customUpdate(
      "UPDATE accounts SET balance = -100 WHERE id = 'acc_card'",
      updates: {db.accounts},
    );
    // A balance correction is one of his movements, not a repair artefact:
    // the repair moves it with the rest and never removes it.
    await seed.addTransaction(AppTransaction(
        id: 'tx_correction',
        type: 'correction',
        amount: 50,
        description: 'Balance correction',
        accountId: 'acc_card',
        categoryId: 'sys_withdraw',
        date: DateTime(2026, 12, 21),
        currency: 'EGP'));
    // And nothing recorded the repair yet.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('debit_ledger_repaired_v1');

    // The next open is the first open that finds the work.
    final app = AppProvider();
    await app.load();

    expect(app.transactions.firstWhere((t) => t.id == 'tx_card').accountId,
        'acc_bank', reason: 'the row still belongs to the card');
    expect(app.accountById('acc_card')!.balance, 0,
        reason: 'the card keeps a figure of its own');
    // The purchase and the correction are both real movements, and both reach
    // the account the money actually leaves.
    expect(app.accountById('acc_bank')!.balance, closeTo(850, 0.001),
        reason: 'the card figure never reached the account');
    expect(
        app.activity.any((a) =>
            a.label == 'Card movements merged into their accounts'),
        isTrue,
        reason: 'the repair happened without a line in the activity log');
    final correction =
        app.transactions.where((t) => t.id == 'tx_correction').toList();
    expect(correction, hasLength(1),
        reason: 'the repair removed one of his corrections');
    expect(correction.single.isCorrection, isTrue);

    // A second open does nothing: the flag holds, and no figure moves twice.
    final again = AppProvider();
    await again.load();
    expect(again.accountById('acc_bank')!.balance, closeTo(850, 0.001),
        reason: 'the repair ran twice and folded the card figure again');
    expect(again.transactions.firstWhere((t) => t.id == 'tx_card').accountId,
        'acc_bank');
  });
}
