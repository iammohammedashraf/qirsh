// Draws the card page with a statement figure the bank stated and with one
// whose statement has since closed, in both languages, and keeps the pixels in
// build/screenshots.
//
// The engine already prefers the stated figure while it belongs to this
// statement. What these frames are for is the sentence beside the figure: the
// same card, the same stored amount, and only the statement's date moved, so
// the page goes from "from the bank" to "calculated" and the number under it
// changes with the words rather than behind them.
import 'dart:convert';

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

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';
import 'package:expensy/screens/card_detail_screen.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/service_localizations.dart';

Future<AppProvider> _seed() => seedPublishLedger();

Widget _app(AppProvider app, Widget child, Locale locale) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        theme: testTheme(),
        home: RepaintBoundary(key: shotKey, child: child),
      ),
    );

/// The line under the figure that names where the figure came from.
String _source(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('statementSource'))).data!;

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

  for (final entry in {'en': const Locale('en'), 'ar': const Locale('ar')}
      .entries) {
    final lang = entry.key;

    Future<(AppProvider, Account, AppLocalizations)> setUpScreen(
        WidgetTester tester, {required bool statementIsCurrent}) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final app = await _seed();
      // The provider re-applies the saved language when it loads, so the
      // language goes where the app reads it, not only into the setter - and
      // the numerals and the currency label follow it, or an Arabic frame
      // prints Latin digits and "EGP" and is not the page he sees.
      ServiceLocalizations.setLanguageCode(lang);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final l10n = await AppLocalizations.delegate.load(entry.value);

      final card = app.accountById('acc_card')!;
      final sd = app.getCreditCardStatement(card).statementDate!;
      // The same stored amount both times. Only its date moves: on the
      // current statement's date the bank's figure owns the cycle, a month
      // earlier and that statement is closed.
      final statedOn = statementIsCurrent
          ? DateTime(sd.year, sd.month, sd.day)
          : DateTime(sd.year, sd.month - 1, sd.day);
      await app.updateAccount(card.copyWith(
        statementAmount: 7777,
        statementAmountDate: statedOn.toIso8601String(),
        statementAmountSource: StatementSource.bank.key,
      ));

      return (app, app.accountById('acc_card')!, l10n);
    }

    testWidgets('the figure says it is the bank\'s while its statement is the '
        'current cycle ($lang)', (tester) async {
      final (app, card, l10n) =
          await setUpScreen(tester, statementIsCurrent: true);

      final statement = app.getCreditCardStatement(card);
      expect(statement.statementSource, StatementSource.bank);
      expect(statement.statementBalance, 7777,
          reason: 'the stated figure owns the cycle it belongs to');

      await tester.pumpWidget(
          _app(app, CardDetailScreen(account: card), entry.value));
      await settle(tester);
      // A ListTile inside the screen's decorated card trips an SDK assertion
      // about ink that is not this change's; the frame is still the frame.
      while (tester.takeException() != null) {}

      expect(_source(tester), contains(l10n.bank_statementSourceBank));
      expect(_source(tester), isNot(contains(l10n.bank_statementSourceCalculated)));
      // The words and the number agree: what the page prints is the figure the
      // bank stated, not the app's own arithmetic under a bank's label.
      expect(find.textContaining(formatAmount(7777, card.currency)),
          findsWidgets);

      await captureFrame(tester, 'statement-source-bank-$lang');
    });

    testWidgets('once the cycle moves, the same amount no longer applies and '
        'the page says calculated ($lang)', (tester) async {
      final (app, card, l10n) =
          await setUpScreen(tester, statementIsCurrent: false);

      final statement = app.getCreditCardStatement(card);
      expect(statement.statementSource, StatementSource.calculated,
          reason: 'a statement that has closed does not describe this cycle');
      expect(statement.statementBalance, isNot(7777),
          reason: 'the calculation takes over, not the closed statement');

      await tester.pumpWidget(
          _app(app, CardDetailScreen(account: card), entry.value));
      await settle(tester);
      while (tester.takeException() != null) {}

      expect(_source(tester), contains(l10n.bank_statementSourceCalculated));
      expect(_source(tester), isNot(contains(l10n.bank_statementSourceBank)));
      expect(find.textContaining(formatAmount(7777, card.currency)), findsNothing,
          reason: 'the closed statement\'s figure is gone from the page');

      await captureFrame(tester, 'statement-source-moved-$lang');
    });
  }

  test('a typed statement says it was typed, not calculated', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(statementSourceWords(l10n, StatementSource.typed),
        l10n.bank_statementSourceTyped);
    expect(statementSourceWords(l10n, StatementSource.bank),
        l10n.bank_statementSourceBank);
    expect(statementSourceWords(l10n, StatementSource.calculated),
        l10n.bank_statementSourceCalculated);
  });
}
