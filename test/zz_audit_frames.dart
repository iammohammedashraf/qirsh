// Audit frames from current main: the accounts screen with a card folded under
// its account and a credit card on its own row, the category delete dialog, and
// the transactions multiselect with its move action. Not committed.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/accounts_screen.dart';
import 'package:expensy/screens/categories_screen.dart';
import 'package:expensy/screens/transactions_screen.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

Future<AppProvider> _seed() async {
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  app.settings.userName = 'Mohamed Ashraf';
  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addAccount(Account(
      id: 'acc_debit_cib',
      name: 'CIB',
      type: 'debit',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5,
      linkedAccountId: 'acc_cib',
      cardNumberLast4: '2812'));
  await app.addAccount(Account(
    id: 'acc_credit',
    name: 'CIB Credit',
    type: 'credit',
    balance: -7420.5,
    currency: 'EGP',
    colorValue: 0xFF8E24AA,
    cardHolderName: 'MOHAMED ASHRAF',
    cardNumberLast4: '4821',
    cardExpiry: '09/29',
    statementDay: 25,
    dueDay: 10,
    creditLimit: 60000,
  ));
  await app.addTransaction(AppTransaction(
      id: 't1',
      type: 'expense',
      amount: 250,
      description: 'Groceries',
      accountId: 'acc_cib',
      categoryId: 'cat_food',
      date: DateTime(2026, 12, 27)));
  await app.addTransaction(AppTransaction(
      id: 't2',
      type: 'expense',
      amount: 90,
      description: 'Coffee',
      accountId: 'acc_debit_cib',
      categoryId: 'cat_food',
      date: DateTime(2026, 12, 28)));
  return app;
}

Widget _app(AppProvider app, String lang, Widget home) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        builder: (context, nav) => RepaintBoundary(key: shotKey, child: nav!),
        home: home,
      ),
    );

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

  Future<AppProvider> boot(WidgetTester tester, String lang, Widget home) async {
    await loadTestFonts();
    await initializeDateFormatting(lang);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ServiceLocalizations.setLanguageCode(lang);
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': lang}),
    });
    addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
    final app = await _seed();
    await tester.pumpWidget(_app(app, lang, home));
    await settle(tester, steps: 16);
    return app;
  }

  for (final lang in ['en', 'ar']) {
    testWidgets('accounts: one account, its card, and a credit card ($lang)',
        (tester) async {
      await boot(tester, lang, const AccountsScreen());
      final branch = find.byKey(const ValueKey('debitBranch_acc_debit_cib'));
      for (final icon in tester.widgetList<Icon>(
          find.descendant(of: branch, matching: find.byType(Icon)))) {
        // ignore: avoid_print
        print('AUDIT $lang icon=${icon.icon?.codePoint} '
            'dir=${Directionality.of(tester.element(branch))}');
      }
      await captureFrame(tester, 'audit-accounts-$lang');

      // The credit card's own row lives on the cards tab.
      await tester.tap(find.text(lang == 'ar' ? 'البطاقات' : 'Cards').first);
      await settle(tester, steps: 16);
      await captureFrame(tester, 'audit-cards-$lang');
    });
  }

  testWidgets('category delete dialog (ar)', (tester) async {
    await loadTestFonts();
    await initializeDateFormatting('ar');
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ServiceLocalizations.setLanguageCode('ar');
    addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': 'ar'}),
    });
    final app = await _seed();
    // The dialog only appears for a category that has rows filed on it; a
    // category with none is deleted outright, which is the other path.
    final target =
        app.categories.firstWhere((c) => !c.id.startsWith('sys'));
    await app.addTransaction(AppTransaction(
        id: 't3',
        type: 'expense',
        amount: 75,
        description: 'Filed row',
        accountId: 'acc_cib',
        categoryId: target.id,
        date: DateTime(2026, 12, 26)));
    await tester.pumpWidget(_app(app, 'ar', const CategoriesScreen()));
    await settle(tester, steps: 16);
    final del = find
        .byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value == 'deleteCategory_${target.id}')
        .first;
    await tester.ensureVisible(del);
    await tester.pump();
    await tester.tap(del);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester, steps: 16);
    await captureFrame(tester, 'audit-category-delete-ar',
        onStage: find.byKey(const Key('moveToCategory')));
  });

  testWidgets('transactions multiselect with move (ar)', (tester) async {
    await boot(tester, 'ar', const TransactionsScreen());
    await tester.longPress(find.text('Groceries').first);
    await settle(tester, steps: 16);
    await captureFrame(tester, 'audit-multiselect-ar',
        onStage: find.byKey(const ValueKey('bulkMoveButton')));
  });
}
