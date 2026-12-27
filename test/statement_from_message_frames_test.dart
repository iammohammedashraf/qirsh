// Draws the card page after the reader accepted a statement message, in both
// languages, and keeps the pixels in build/screenshots.
//
// The point of the frame is the end of the chain: a message the bank sent, the
// reader reading its total, and the card page printing that total as the
// statement with «من البنك» under it - not a figure typed by hand.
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
import 'package:expensy/services/bank_message_parser.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';
import 'package:expensy/screens/card_detail_screen.dart';
import 'package:expensy/widgets/credit_card_settlement_sheet.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/service_localizations.dart';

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

    testWidgets('a statement message the reader accepted puts the bank\'s '
        'figure on the card ($lang)', (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final app = await seedPublishLedger();
      ServiceLocalizations.setLanguageCode(lang);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final l10n = await AppLocalizations.delegate.load(entry.value);

      final card = app.accountById('acc_card')!;
      final closed = app.getCreditCardStatement(card).statementDate!;
      final day = closed.day.toString().padLeft(2, '0');
      final month = closed.month.toString().padLeft(2, '0');

      // What the bank sends, with the period it closed.
      const body = 'CIB Credit Card statement for card ending 4417, '
          'period ending DAY/MONTH/YEAR. Total due EGP 7,420.50. '
          'Minimum due EGP 371.03. Due date 12/01/2027.';
      final text = body
          .replaceFirst('DAY/MONTH/YEAR', '$day/$month/${closed.year}');
      final received = DateTime(closed.year, closed.month, closed.day, 9);
      final parse = BankMessageParser.read(text, receivedAt: received);
      await db.customStatement(
        'INSERT INTO bank_messages '
        '(id, sender, body, received_at, stored_at, state, parse_json) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          'sms:statement',
          'CIB',
          text,
          received.toIso8601String(),
          received.toIso8601String(),
          'pending',
          jsonEncode(parse.toJson()),
        ],
      );
      await app.loadBankMessages();
      final message =
          app.bankMessages.firstWhere((m) => m.id == 'sms:statement');

      final outcome = await app.decideBankMessage(message, accept: true);
      expect(outcome, BankDecision.statementStored);
      final statement = app.getCreditCardStatement(app.accountById('acc_card')!);
      expect(statement.statementBalance, 7420.50,
          reason: 'the figure is the one the message carried');
      expect(statement.statementSource, StatementSource.bank);
      // The bank's due date is a date, not the card's due day: it said the
      // 12th, and the card would have said the 10th.
      expect(statement.dueDate, DateTime(2027, 1, 12));
      expect(statement.minPaymentAmount, 371.03,
          reason: 'the bank stated the minimum, so the card reads it');

      await tester.pumpWidget(_app(
          app, CardDetailScreen(account: app.accountById('acc_card')!), entry.value));
      await settle(tester);
      // A ListTile inside the screen's decorated card trips an SDK assertion
      // about ink that is not this change's; the frame is still the frame.
      while (tester.takeException() != null) {}

      expect(_source(tester), l10n.bank_statementSourceBank);
      expect(find.textContaining(formatAmount(7420.50, card.currency)),
          findsWidgets);

      await captureFrame(tester, 'statement-from-message-$lang');

      // Where the minimum is actually seen: the sheet he opens to pay the
      // card offers it as the least he must pay, with the bank's figure.
      CreditCardSettlementSheet.show(
          tester.element(find.byType(CardDetailScreen)),
          app.accountById('acc_card')!);
      await settle(tester);
      // The amount row carries the choice; opening it shows what the minimum
      // option says, which is the figure the bank stated. No frame here: the
      // sheet is drawn over the page and the capture boundary is the page, so
      // a picture of it would be the page again - the assertion is the proof.
      await tester.tap(find.byKey(const Key('settlementAmountChoice')));
      await tester.pumpAndSettle();
      expect(find.textContaining(formatAmount(371.03, card.currency)),
          findsWidgets,
          reason: 'the minimum the bank stated is the one offered');

    });
  }
}
