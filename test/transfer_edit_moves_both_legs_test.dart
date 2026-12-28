import 'package:drift/native.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/utils/transfer_pairs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late AppProvider provider;

  Account acc(String id, String name, double balance) => Account(
      id: id,
      name: name,
      type: 'cash',
      balance: balance,
      currency: 'EGP',
      colorValue: 0xFF1976D2,
      createdAt: DateTime(2026, 1, 1));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    provider = AppProvider();
    final cib = acc('acc_cib', 'CIB', 5000);
    final cash = acc('acc_cash', 'Cash', 100);
    await db.insertAccount(cib);
    await db.insertAccount(cash);
    provider.accounts = [cib, cash];
    provider.categories = const [];
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  double balance(String id) =>
      provider.accounts.firstWhere((a) => a.id == id).balance;

  test('editing a transfer amount writes the same figure on both legs',
      () async {
    final created = await provider.addTransfer(
      fromId: 'acc_cib',
      toId: 'acc_cash',
      fromAmount: 700,
    );
    expect(created, isNotNull);
    expect(balance('acc_cib'), 4300);
    expect(balance('acc_cash'), 800);

    final group = created!.transferGroupId;
    final out = provider.transactions
        .firstWhere((t) => t.transferGroupId == group && t.type == 'expense');
    final inn = provider.transactions
        .firstWhere((t) => t.transferGroupId == group && t.type == 'income');

    await provider.updateTransaction(out.copyWith(amount: 100), out);

    final legs =
        provider.transactions.where((t) => t.transferGroupId == group).toList();
    expect(legs.length, 2, reason: 'a transfer is still two rows');
    expect(legs.every((t) => t.amount == 100), isTrue,
        reason: 'the legs moved together: no leg is left holding 700');
    expect(provider.transactions.firstWhere((t) => t.id == inn.id).amount, 100,
        reason: 'the destination leg took the edited amount');

    final pair = pairTransfers(provider.transactions)[group]!;
    expect(pair.out.amount, pair.inn.amount);

    expect(balance('acc_cib'), 4900);
    expect(balance('acc_cash'), 200);

    final stored =
        (await db.getTransactions()).firstWhere((t) => t.id == inn.id);
    expect(stored.amount, 100, reason: 'the write reached the database');
  });

  test('the repair pass puts a pair already split back in step', () async {
    final out = AppTransaction(
      id: 'tx_out',
      type: 'expense',
      amount: 100,
      description: 'Transfer out',
      accountId: 'acc_cib',
      categoryId: 'sys_transfer',
      date: DateTime(2026, 12, 28, 12),
      transferGroupId: 'grp_fix',
    );
    final inn = AppTransaction(
      id: 'tx_in',
      type: 'income',
      amount: 700,
      description: 'Transfer in',
      accountId: 'acc_cash',
      categoryId: 'sys_transfer',
      date: DateTime(2026, 12, 28, 12),
      transferGroupId: 'grp_fix',
    );
    await db.insertTransaction(out);
    await db.insertTransaction(inn);
    provider.transactions = [out, inn];
    provider.accounts = [acc('acc_cib', 'CIB', 4900), acc('acc_cash', 'Cash', 800)];

    await provider.repairSplitTransferLegs();

    expect(provider.splitTransferLegsRepaired, 1);
    final pair = pairTransfers(provider.transactions)['grp_fix']!;
    expect(pair.out.amount, 100);
    expect(pair.inn.amount, 100, reason: 'the leg that was left behind is 100');
    expect(balance('acc_cash'), 200,
        reason: 'Cash gives back the 600 the transfer no longer moved');
    expect(balance('acc_cib'), 4900, reason: 'the edited leg was already right');
    final storedIn =
        (await db.getTransactions()).firstWhere((t) => t.id == 'tx_in');
    expect(storedIn.amount, 100);
  });

  test('a pair in two currencies is left alone', () async {
    final usd = Account(
        id: 'acc_usd',
        name: 'USD',
        type: 'cash',
        balance: 0,
        currency: 'USD',
        colorValue: 0xFF1976D2,
        createdAt: DateTime(2026, 1, 1));
    await db.insertAccount(usd);
    provider.accounts = [...provider.accounts, usd];
    final out = AppTransaction(
      id: 'tx_out2',
      type: 'expense',
      amount: 100,
      description: 'Transfer out',
      accountId: 'acc_cib',
      categoryId: 'sys_transfer',
      date: DateTime(2026, 12, 28, 12),
      transferGroupId: 'grp_fx',
    );
    final inn = AppTransaction(
      id: 'tx_in2',
      type: 'income',
      amount: 2,
      description: 'Transfer in',
      accountId: 'acc_usd',
      categoryId: 'sys_transfer',
      date: DateTime(2026, 12, 28, 12),
      transferGroupId: 'grp_fx',
    );
    await db.insertTransaction(out);
    await db.insertTransaction(inn);
    provider.transactions = [out, inn];

    await provider.repairSplitTransferLegs();

    expect(provider.splitTransferLegsRepaired, 0);
    final pair = pairTransfers(provider.transactions)['grp_fx']!;
    expect(pair.inn.amount, 2, reason: 'the converted figure is not this figure');
  });
}
