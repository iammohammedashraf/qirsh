// The account's movements and the card's movements are one set, shown in both
// places.
//
// A debit card and its account are one pot of money. Once the first-open repair
// has run, a row lives on the account and remembers the card it was paid with,
// and both screens list it: the account by its account, the card by the row's
// paid-via card. Two lists, one set of movements.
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

  test('one row shows on the account and on its card', () async {
    final seed = AppProvider();
    await seed.load();
    seed.settings.currency = 'EGP';
    await seed.addAccount(Account(
        id: 'acc_bank2',
        name: 'Bank',
        type: 'bank',
        balance: 1000,
        currency: 'EGP',
        colorValue: 0xFF1E88E5));
    await seed.addAccount(Account(
        id: 'acc_card2',
        name: 'Debit card',
        type: 'debit',
        balance: 0,
        currency: 'EGP',
        colorValue: 0xFF1565C0,
        linkedAccountId: 'acc_bank2'));
    await seed.addTransaction(AppTransaction(
        id: 'tx_one_row',
        type: 'expense',
        amount: 120,
        description: 'Fuel',
        accountId: 'acc_card2',
        categoryId: 'cw_food_grocery',
        date: DateTime(2026, 12, 22),
        currency: 'EGP'));
    // What the old build left: the row filed on the card.
    await db.customUpdate(
      "UPDATE transactions SET account_id = 'acc_card2' WHERE id = 'tx_one_row'",
      updates: {db.transactions},
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('debit_ledger_repaired_v1');

    final app = AppProvider();
    await app.load();

    final row = app.transactions.firstWhere((t) => t.id == 'tx_one_row');
    // The account's list: the row's own account is the account.
    expect(row.accountId, 'acc_bank2',
        reason: 'the row is not on the account that holds the money');
    // The card's list: the same filters card_detail_screen draws with.
    final onCard = app.transactions.where((t) =>
        t.accountId == 'acc_card2' || t.paidViaAccountId == 'acc_card2');
    expect(onCard.map((t) => t.id), contains('tx_one_row'),
        reason: 'the card screen would not list the row it paid for');
    final onAccount = app.transactions.where((t) => t.accountId == 'acc_bank2');
    expect(onAccount.map((t) => t.id), contains('tx_one_row'));
  });
}
