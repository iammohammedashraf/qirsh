// Draws the row a payment message opens: the card as the destination, and the
// account it came from left for him to pick, in both languages.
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
import 'support/test_theme.dart';
import 'package:expensy/screens/bank_entry_edit_screen.dart';
import 'package:expensy/utils/service_localizations.dart';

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

    testWidgets('a payment message asks which account it came from ($lang)',
        (tester) async {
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

      final app = AppProvider();
      await app.load();
      await app.addAccount(Account(
        id: 'card1',
        name: 'CIB Credit',
        type: 'credit',
        balance: -500,
        currency: 'EGP',
        colorValue: 0xFF8E24AA,
        cardNumberLast4: '4821',
        statementDay: 25,
        dueDay: 10,
        creditLimit: 20000,
      ));
      await app.addAccount(Account(
        id: 'bank1',
        name: 'CIB Current',
        type: 'bank',
        balance: 5000,
        currency: 'EGP',
        colorValue: 0xFF1565C0,
      ));
      await app.load();

      final body =
          'CIB: Payment received EGP 300.00 on card ending 4821. Thank you.';
      final received = DateTime(2026, 12, 24, 9);
      final parse = BankMessageParser.read(body, receivedAt: received);
      expect(parse.kind, BankMessageKind.payment);
      await db.customStatement(
        'INSERT INTO bank_messages '
        '(id, sender, body, received_at, stored_at, state, parse_json) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [
          'sms:payment',
          'CIB',
          body,
          received.toIso8601String(),
          received.toIso8601String(),
          'pending',
          jsonEncode(parse.toJson()),
        ],
      );
      await app.loadBankMessages();
      final message = app.bankMessages.firstWhere((m) => m.id == 'sms:payment');

      await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: entry.value,
          theme: testTheme(),
          home: RepaintBoundary(
            key: shotKey,
            child: BankEntryEditScreen(message: message),
          ),
        ),
      ));
      await settle(tester);

      final l10n = await AppLocalizations.delegate.load(entry.value);
      // The card is the destination and the account is the question.
      expect(find.text(l10n.bank_editPaidFrom), findsOneWidget);
      expect(find.text(l10n.bank_editToAccount), findsOneWidget);

      await captureFrame(tester, 'payment-row-$lang');
    });
  }
}
