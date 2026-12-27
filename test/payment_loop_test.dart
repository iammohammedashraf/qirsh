// The half a person actually touches: a payment row with no source, the account
// picked in the form, saved, and the entry written once - the transfer he just
// described, from the account he named, moving both balances one time.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/services/bank_message_parser.dart';

import 'support/test_theme.dart';
import 'package:expensy/screens/bank_entry_edit_screen.dart';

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

  testWidgets('he picks the account on the row, saves, and the payment is '
      'written once', (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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

    const body =
        'CIB: Payment received EGP 300.00 on card ending 4821. Thank you.';
    final received = DateTime(2026, 12, 24, 9);
    final parse = BankMessageParser.read(body, receivedAt: received);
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
    var message = app.bankMessages.firstWhere((m) => m.id == 'sms:payment');

    // With no source it asks, and writes nothing.
    expect(await app.decideBankMessage(message, accept: true),
        BankDecision.needsDestination);
    expect(app.transactions, isEmpty);
    expect(app.accountById('card1')!.balance, -500.0);

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: BankEntryEditScreen(message: message),
      ),
    ));
    await tester.pumpAndSettle();

    // The picker the person touches: it starts empty, and he picks the account
    // the money left.
    final picker = find.byKey(const Key('bank_edit_account'));
    expect(picker, findsOneWidget);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('CIB Current').last);
    await tester.pumpAndSettle();
    expect(find.text('CIB Current'), findsWidgets,
        reason: 'the field shows the account he picked');

    await tester.tap(find.byKey(const Key('bank_edit_save')));
    await tester.pumpAndSettle();

    // What he saved is the draft the decision will read.
    message = app.bankMessages.firstWhere((m) => m.id == 'sms:payment');
    expect(message.draft?.accountId, 'bank1',
        reason: 'the account he picked is the source');
    expect(message.draft?.toAccountId, 'card1',
        reason: 'the card the message named is the destination');

    final outcome = await app.decideBankMessage(message, accept: true);
    expect(outcome, BankDecision.paymentWritten);

    // One transfer, from the account he named onto the card, moving both
    // balances exactly once.
    expect(app.accountById('card1')!.balance, -200.0);
    expect(app.accountById('bank1')!.balance, 4700.0);
    // A transfer is two rows: out of the account, and onto the card.
    expect(app.transactions.length, 2);
    final out = app.transactions.firstWhere((t) => t.accountId == 'bank1');
    final into = app.transactions.firstWhere((t) => t.accountId == 'card1');
    expect(out.isTransfer, isTrue);
    expect(into.isTransfer, isTrue);
    expect(out.amount, 300.0);
    expect(into.amount, 300.0);

    // And accepting again does not pay the card a second time.
    final again = await app.decideBankMessage(
        app.bankMessages.firstWhere((m) => m.id == 'sms:payment'),
        accept: true);
    expect(again, BankDecision.alreadyRecorded);
    expect(app.accountById('card1')!.balance, -200.0);
    expect(app.accountById('bank1')!.balance, 4700.0);
    expect(app.transactions.length, 2,
        reason: 'a transfer is two rows: out of the account and onto the card');

    // Let anything the save scheduled finish before the tree goes away.
    await tester.pump(const Duration(seconds: 2));
  });
}
