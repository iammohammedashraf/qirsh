// Draws stage 2 at phone size, in both languages: a transfer the reader
// recognised, one it left in review, and an entry edited after it was written.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/bank_entry_edit_screen.dart';
import 'package:expensy/theme/ember.dart';
import 'package:expensy/widgets/entry_card.dart';
import 'package:expensy/screens/bank_review_screen.dart';
import 'package:expensy/services/bank_message_parser.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

Widget _app(AppProvider app, Widget child, String lang) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        home: RepaintBoundary(key: shotKey, child: child),
      ),
    );

Future<AppProvider> _seed({List<String> bodies = const []}) async {
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  app.settings.bankSenders = ['CIB'];
  await app.addAccount(Account(
    id: 'acc_bank',
    name: 'CIB Current',
    type: 'bank',
    balance: 26400,
    currency: 'EGP',
    colorValue: 0xFF1E88E5,
    cardNumberLast4: '1234',
  ));
  await app.addAccount(Account(
    id: 'acc_card',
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

  final received = DateTime(2026, 12, 24, 9, 12);
  var i = 0;
  for (final body in bodies) {
    final parse = BankMessageParser.read(body, receivedAt: received);
    await AppDatabase.instance.customStatement(
      'INSERT OR IGNORE INTO bank_messages '
      '(id, sender, body, received_at, stored_at, state, parse_json) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        'sms:t${i++}',
        'CIB',
        body,
        received.toIso8601String(),
        received.toIso8601String(),
        'pending',
        jsonEncode(parse.toJson()),
      ],
    );
  }
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  app.settings.bankSenders = ['CIB'];
  await app.loadBankMessages();
  return app;
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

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

  for (final lang in ['en', 'ar']) {
    testWidgets('a transfer between two of his accounts ($lang)',
        (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      _phone(tester);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await _seed(bodies: const [
        'CIB: Transfer of EGP 5,000.00 from account ending 1234 to account ending 4821 on 23/12. Fees EGP 25.00',
      ]);
      ServiceLocalizations.setLanguageCode(lang);
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));

      await tester.pumpWidget(_app(app, const BankReviewScreen(), lang));
      await settle(tester);

      final l10n = AppLocalizations.of(
          tester.element(find.byType(BankReviewScreen)))!;
      expect(find.text(l10n.bank_kindTransfer), findsOneWidget);
      expect(find.text(l10n.bank_accept), findsOneWidget);
      await captureFrame(tester,
          lang == 'en' ? 'bank-4-transfer' : 'bank-4-transfer-$lang');
    });

    testWidgets('a transfer with an end it cannot place ($lang)',
        (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      _phone(tester);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await _seed(bodies: const [
        'CIB: Transfer of EGP 900.00 from account ending 1234 to account ending 9999 on 23/12',
      ]);
      ServiceLocalizations.setLanguageCode(lang);
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));

      await tester.pumpWidget(_app(app, const BankReviewScreen(), lang));
      await settle(tester);

      final l10n = AppLocalizations.of(
          tester.element(find.byType(BankReviewScreen)))!;
      // The reason it was left alone is on the row, not only in a message.
      expect(find.text(l10n.bank_transferUnclear), findsOneWidget);
      await captureFrame(tester,
          lang == 'en' ? 'bank-5-transfer-unclear' : 'bank-5-transfer-unclear-$lang');
    });

    testWidgets('the account picker sheet ($lang)', (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      _phone(tester);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await _seed(bodies: const [
        'CIB: Transfer of EGP 5,000.00 from account ending 1234 to account ending 4821 on 23/12. Fees EGP 25.00',
      ]);
      ServiceLocalizations.setLanguageCode(lang);
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
      final m = app.bankMessages.first;

      // The boundary goes around the whole app here, not around the screen:
      // the sheet is a route on the navigator's overlay, and a boundary inside
      // the app cannot see it. That is why the frame taken from the screen
      // above came back identical to the screen itself.
      await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: RepaintBoundary(
          key: shotKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(lang),
            theme: testTheme(),
            home: BankEntryEditScreen(message: m),
          ),
        ),
      ));
      await settle(tester);
      await tester.tap(find.byKey(const Key('bank_edit_account')));
      await settle(tester, steps: 12);
      await captureFrame(tester,
          lang == 'en' ? 'bank-8-account-picker' : 'bank-8-account-picker-$lang',
          onStage: find.byType(EmberFloatCard));
    });

    testWidgets('an entry edited after it was written ($lang)', (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      _phone(tester);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await _seed(bodies: const [
        'CIB: Transfer of EGP 5,000.00 from account ending 1234 to account ending 4821 on 23/12. Fees EGP 25.00',
      ]);
      ServiceLocalizations.setLanguageCode(lang);
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));

      // Accepted, then corrected: the amount and the fee he actually paid.
      final m = app.bankMessages.first;
      await app.decideBankMessage(m, accept: true);
      final accepted = app.bankMessages.first;
      await app.saveBankEdit(
        accepted,
        const BankDraft(amount: 5200.00, feeAmount: 30.00, isTransfer: true),
      );
      final edited = app.bankMessages.first;

      await tester.pumpWidget(
          _app(app, BankEntryEditScreen(message: edited), lang));
      await settle(tester);

      final l10n =
          AppLocalizations.of(tester.element(find.byType(BankEntryEditScreen)))!;
      expect(find.text(l10n.bank_editTitle), findsOneWidget);
      // The save is the app's own dark save, not a filled pill: the frame that
      // showed it cyan was the one screen where the action was the lightest
      // thing on it. EmberSaveButton is solid dark on every sheet.
      expect(find.byType(EmberSaveButton), findsOneWidget);
      expect(find.widgetWithText(FilledButton, l10n.bank_editSave), findsNothing);
      // The form is one entry card: the figure is the hero, and every other
      // field is a row whose name is the row's own - no field draws a label on
      // an outline, which is what the frame he sent showed cutting through the
      // words.
      expect(find.byType(EntryCard), findsOneWidget,
          reason: 'the form is the one entry card');
      expect(
          tester.widget(find.byKey(const Key('bank_edit_amount'))),
          isA<EntryAmountHero>(),
          reason: 'the amount is the card hero');
      for (final entry in {
        'bank_edit_description': l10n.bank_editDescription,
        'bank_edit_account': l10n.bank_editAccount,
        'bank_edit_fee': l10n.bank_editFee,
      }.entries) {
        expect(find.byKey(Key(entry.key)), findsOneWidget,
            reason: '${entry.key} is missing from the card');
        expect(find.text(entry.value), findsWidgets,
            reason: '${entry.key} lost its name');
      }
      expect(find.text(l10n.bank_editTransferSub), findsOneWidget,
          reason: 'the transfer line is on the card, in full');
      await captureFrame(tester,
          lang == 'en' ? 'bank-6-edited-after' : 'bank-6-edited-after-$lang');

      // The account is chosen on the app's own sheet, not on a dropdown menu:
      // the menu drew its own list over the page, with its scrollbar lying
      // across the rows and its last row cut off at the bottom edge. The frame
      // is the proof that the list ends with room under it.
      await tester.tap(find.byKey(const Key('bank_edit_account')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(EmberFloatCard), findsOneWidget,
          reason: 'the account list opens on the app own sheet');
      expect(find.byType(EmberRow), findsWidgets,
          reason: 'the account list is on the sheet, one row per account');
      // One row per account he has, on a list that ends inside the card
      // instead of running off the bottom edge of a menu.
      expect(
          find.descendant(
              of: find.byType(EmberFloatCard),
              matching: find.byType(EmberRow)),
          findsNWidgets(app.accounts.length));
    });
  }
}
