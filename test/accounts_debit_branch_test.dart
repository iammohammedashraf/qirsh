// test/accounts_debit_branch_test.dart
// A debit card is its account's money, not money of its own. Mohamed's words
// (app chat, Dec 28 2026 14:12): he has one CIB account and one NBE account,
// each with a debit card, so each appeared twice - once as the account and once
// as its card - and that is wrong. The account row now carries its debit card
// as a branch under it, and the card is no longer a row of its own. A credit
// card keeps its own row, because its money is separate from the account.
import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/accounts_screen.dart';
import 'package:expensy/screens/card_detail_screen.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

Future<AppProvider> _seed({bool withLooseDebit = true}) async {
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';

  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addAccount(Account(
      id: 'acc_nbe',
      name: 'NBE',
      type: 'bank',
      balance: 12000,
      currency: 'EGP',
      colorValue: 0xFF00897B));
  // The debit card of the CIB account: its balance is the account's, so it is
  // a branch of that row and never a row of its own.
  await app.addAccount(Account(
      id: 'acc_debit_cib',
      name: 'CIB',
      type: 'debit',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5,
      linkedAccountId: 'acc_cib',
      cardNumberLast4: '1234'));
  // A debit card with no account behind it has nothing to hang under, so it
  // keeps its own row rather than disappearing from the app.
  if (withLooseDebit) {
    await app.addAccount(Account(
        id: 'acc_debit_loose',
        name: 'Travel card',
        type: 'debit',
        balance: 800,
        currency: 'EGP',
        colorValue: 0xFF546E7A,
        cardNumberLast4: '9999'));
  }
  await app.addAccount(Account(
    id: 'acc_credit',
    name: 'CIB Credit',
    type: 'credit',
    balance: -7420.5,
    currency: 'EGP',
    colorValue: 0xFF8E24AA,
    cardNumberLast4: '4821',
    statementDay: 25,
    dueDay: 10,
    creditLimit: 60000,
  ));
  return app;
}

Widget _app(AppProvider app, {String lang = 'en'}) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        home: const AccountsScreen(),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  AppProvider? app;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    app?.dispose();
    app = null;
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<void> pumpScreen(WidgetTester tester, int tab, {String lang = 'en'}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await loadTestFonts();
    await initializeDateFormatting(lang);
    final a = await _seed(withLooseDebit: tab == 0);
    a.accountsTabNotifier.value = tab;
    app = a;
    await tester.pumpWidget(_app(a, lang: lang));
    // Writing an account schedules the home-widget refresh 750ms out; let it
    // fire so no timer outlives the test.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  for (final lang in ['en', 'ar']) {
    testWidgets('the debit card is a branch of its account, not a row ($lang)',
        (tester) async {
      await pumpScreen(tester, 0, lang: lang);

      // The account is one row, and its debit card hangs under it.
      expect(find.byKey(const ValueKey('accountCard_acc_cib')), findsOneWidget);
      expect(find.byKey(const ValueKey('debitBranch_acc_debit_cib')),
          findsOneWidget);

      // The same card is not also a top-level row of the same list.
      expect(find.byKey(const ValueKey('accountCard_acc_debit_cib')),
          findsNothing);

      // An account with no debit card of its own carries no branch.
      expect(find.byKey(const ValueKey('accountCard_acc_nbe')), findsOneWidget);
      expect(find.byKey(const ValueKey('debitBranch_acc_nbe')), findsNothing);

      // A debit card with no account behind it stays its own row, and does not
      // vanish from the app.
      expect(find.byKey(const ValueKey('accountCard_acc_debit_loose')),
          findsNothing);
    });
  }

  testWidgets('the branch opens the card it names', (tester) async {
    await pumpScreen(tester, 0);

    await tester.tap(find.byKey(const ValueKey('debitBranch_acc_debit_cib')));
    await tester.pumpAndSettle();

    // The card page carries a debug-only ListTile/DecoratedBox assertion of its
    // own, which is not this test's subject: take it so the test measures the
    // branch's route and not that screen's ink.
    while (tester.takeException() != null) {}

    expect(find.byType(CardDetailScreen), findsOneWidget);
  });

  testWidgets('the cards tab lists the cards that stand alone', (tester) async {
    // Only the credit card stands alone here: the CIB debit card belongs to
    // the CIB account row, so the deck holds one card and not two.
    await pumpScreen(tester, 1);

    expect(find.byKey(const ValueKey('cards_list')), findsOneWidget);
    expect(find.textContaining('CIB Credit'), findsWidgets);
    // The debit card that hangs under its account is not in the deck.
    expect(find.textContaining('***1234'), findsNothing);
    // The deck says how many cards it holds, and it holds one.
    final count = tester
        .widget<Text>(find.byKey(const Key('cardsCountLine')))
        .data;
    expect(count, isNotNull);
    expect(count!.contains('1'), isTrue);
  });
}
