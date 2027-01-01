// The repair is shown before it is done.
//
// The screen's job is to make the move legible - how many rows, from which
// card, what the card reads on its own, and what the account becomes - and to
// write nothing until the user accepts. Both halves are checked here: the
// numbers on the screen, cancel leaving the data alone, and accept moving it.
import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/debit_ledger_review_screen.dart';
import 'package:expensy/utils/numerals.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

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

  Future<AppProvider> seedWithOldRow({double amount = 400.0}) async {
    final app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    await app.addAccount(Account(
        id: 'acc_bank',
        name: 'Bank',
        type: 'bank',
        balance: 1000,
        currency: 'EGP',
        colorValue: 0xFF1E88E5));
    await app.addAccount(Account(
        id: 'acc_debit',
        name: 'Debit Card',
        type: 'debit',
        balance: 0,
        currency: 'EGP',
        colorValue: 0xFF1565C0,
        linkedAccountId: 'acc_bank'));
    await db.insertTransaction(AppTransaction(
      id: 'tx_old',
      type: 'expense',
      amount: amount,
      description: 'Old row',
      accountId: 'acc_debit',
      categoryId: 'cat_food',
      date: DateTime(2027, 1, 1),
      currency: 'EGP',
    ));
    await db.customUpdate(
      'UPDATE accounts SET balance = balance - ? WHERE id = ?',
      variables: [Variable<double>(amount), const Variable<String>('acc_debit')],
      updates: {db.accounts},
    );
    app.accounts = await db.getAccounts();
    app.transactions = await db.getTransactions();
    return app;
  }

  Widget wrap(AppProvider app) => ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: testTheme(),
          home: const DebitLedgerReviewScreen(),
        ),
      );

  testWidgets('it shows the move, and cancel writes nothing', (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = await seedWithOldRow();
    Numerals.setLanguageCode('en');
    await tester.pumpWidget(wrap(app));
    await settle(tester);

    expect(find.text('One ledger'), findsOneWidget);
    expect(find.textContaining('1 rows move to Bank'), findsOneWidget);
    expect(find.textContaining('The card reads'), findsOneWidget);
    expect(find.textContaining('The account goes from'), findsOneWidget);

    await tester.tap(find.byKey(const Key('debitLedgerCancel')));
    await settle(tester);

    expect(app.accountById('acc_debit')!.balance, closeTo(-400, 0.001),
        reason: 'cancel leaves the card exactly as it was');
    final stored = await db.getAccounts();
    expect(stored.firstWhere((a) => a.id == 'acc_debit').balance,
        closeTo(-400, 0.001));
    expect(app.transactions.firstWhere((t) => t.id == 'tx_old').accountId,
        'acc_debit');
  });

  testWidgets('accept moves the rows and folds the figure', (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = await seedWithOldRow();
    Numerals.setLanguageCode('en');
    await tester.pumpWidget(wrap(app));
    await settle(tester);

    await tester.tap(find.byKey(const Key('debitLedgerAccept')));
    await settle(tester);

    expect(app.accountById('acc_debit')!.balance, 0);
    expect(app.accountById('acc_bank')!.balance, closeTo(600, 0.001),
        reason: 'the money reached the account it left');
    expect(app.transactions.firstWhere((t) => t.id == 'tx_old').accountId,
        'acc_bank');
  });
}
