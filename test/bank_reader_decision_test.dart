// test/bank_reader_decision_test.dart
//
// The stage-1 rule, as a test: nothing is written until he accepts, and a
// rejected message writes nothing at all.
//
// The account, the entry and the statement slot are read back from the app's
// own state after the decision, not from the row that recorded it, because the
// promise is about his accounts and not about the reader's bookkeeping.
import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/services/bank_message_parser.dart';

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
  });

  Future<AppProvider> seeded() async {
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
    await app.load();
    return app;
  }

  Future<BankMessage> store(AppProvider app, String body,
      {String id = 'sms:1', DateTime? at}) async {
    final received = at ?? DateTime(2026, 12, 24, 9);
    final parse = BankMessageParser.read(body, receivedAt: received);
    await db.customStatement(
      'INSERT INTO bank_messages '
      '(id, sender, body, received_at, stored_at, state, parse_json) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        id,
        'CIB',
        body,
        received.toIso8601String(),
        received.toIso8601String(),
        'pending',
        jsonEncode(parse.toJson()),
      ],
    );
    await app.loadBankMessages();
    return app.bankMessages.firstWhere((m) => m.id == id);
  }

  test('a rejected message writes nothing', () async {
    final app = await seeded();
    final before = app.accounts.first.balance;
    final m = await store(app,
        'CIB: Purchase of EGP 250.00 on card ending 4821 at CARREFOUR on 22/12');

    final outcome = await app.decideBankMessage(m, accept: false);

    expect(outcome, BankDecision.rejected);
    expect(app.transactions, isEmpty,
        reason: 'a rejected message must not create an entry');
    expect(app.accounts.first.balance, before,
        reason: 'a rejected message must not move a balance');
    final row = await db
        .customSelect('SELECT state FROM bank_messages WHERE id = ?',
            variables: [Variable.withString(m.id)])
        .getSingle();
    expect(row.data['state'], 'rejected');
  });

  test('an accepted charge writes one entry on the card it names', () async {
    final app = await seeded();
    final m = await store(app,
        'CIB: Purchase of EGP 250.00 on card ending 4821 at CARREFOUR on 22/12');

    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.entryWritten);
    expect(app.transactions.length, 1);
    final tx = app.transactions.first;
    expect(tx.type, 'expense');
    expect(tx.amount, 250.00);
    expect(tx.accountId, 'card1');
    expect(tx.description, 'CARREFOUR');
    expect(tx.date, DateTime(2026, 12, 22));
    expect(tx.note, contains('Purchase of EGP 250.00'),
        reason: 'the raw message stays with the entry it produced');
  });

  test('the same amount on the same day is linked, not doubled', () async {
    final app = await seeded();
    await app.addTransaction(AppTransaction(
      id: 'existing',
      type: 'expense',
      amount: 250.00,
      description: 'Carrefour',
      accountId: 'card1',
      categoryId: 'cw_general_misc',
      date: DateTime(2026, 12, 22),
    ));
    final m = await store(app,
        'CIB: Purchase of EGP 250.00 on card ending 4821 at CARREFOUR on 22/12');

    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.alreadyRecorded);
    expect(app.transactions.length, 1);
    expect(app.bankMessages.first.transactionId, 'existing');
  });

  test('an accepted payment asks for the account it came from', () async {
    final app = await seeded();
    final m = await store(
        app, 'CIB: Payment received of EGP 1,000.00 on card ending 4821');

    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.needsDestination,
        reason: 'the message names the card, never the account it came from');
    expect(app.transactions, isEmpty);
  });

  test('a message naming a card the app does not hold stays pending',
      () async {
    final app = await seeded();
    final m = await store(app,
        'CIB: Purchase of EGP 90.00 on card ending 9999 at UBER on 22/12');

    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.needsAccount);
    expect(app.transactions, isEmpty);
    expect(app.bankMessages.first.isPending, isTrue);
  });

  test('an accepted statement message stores the figure the bank stated',
      () async {
    final app = await seeded();
    final card = app.accounts.first;
    final closed = app.getCreditCardStatement(card).statementDate!;

    final m = await store(app,
        'CIB Credit Card statement for card ending 4821, period ending 25/12/2026. '
        'Total due EGP 7,420.50. Minimum due EGP 371.03. Due date 10/01/2027.');

    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.statementStored);
    expect(app.transactions, isEmpty, reason: 'a statement is not an entry');
    final stored = app.accounts.first;
    expect(stored.statementAmount, 7420.50);
    expect(stored.statementAmountSource, StatementSource.bank.key,
        reason: 'the figure is the bank\'s, not his typing');
    // The figure is stored against the statement the message describes, which
    // is the one the card page reads right now - the whole point of computing
    // the date from the card's own statement day.
    expect(DateTime.parse(stored.statementAmountDate!), closed);

    final statement = app.getCreditCardStatement(app.accounts.first);
    expect(statement.statementBalance, 7420.50);
    expect(statement.statementSource, StatementSource.bank);
  });

  test('a statement message from a closed cycle does not govern this one',
      () async {
    final app = await seeded();
    final card = app.accounts.first;
    final closed = app.getCreditCardStatement(card).statementDate!;
    final calculatedNow = app.getCreditCardStatement(card).statementBalance;

    // The same total, one cycle earlier. That statement has closed, so the
    // card keeps its own calculation and the stored figure is not read.
    final m = await store(app,
        'CIB Credit Card statement for card ending 4821, period ending 25/11/2026. '
        'Total due EGP 7,420.50. Minimum due EGP 371.03. Due date 10/12/2026.');

    final outcome = await app.decideBankMessage(m, accept: true);
    expect(outcome, BankDecision.statementStored);
    expect(app.accounts.first.statementAmount, 7420.50);

    final statement = app.getCreditCardStatement(app.accounts.first);
    expect(statement.statementSource, StatementSource.calculated);
    expect(statement.statementBalance, calculatedNow);
    expect(statement.statementBalance, isNot(7420.50));
    expect(closed, isNot(DateTime(2026, 11, 25)));
  });

  test('the typed figure is stored, and the card reads it', () async {
    final app = await seeded();
    final card = app.accounts.first;
    final calculated = app.getCreditCardStatement(card);
    final closed = calculated.statementDate!;

    await app.setCardStatement(
      account: card,
      amount: 5000.00,
      closedOn: closed,
      source: StatementSource.typed,
    );

    final statement = app.getCreditCardStatement(app.accounts.first);
    expect(statement.statementBalance, 5000.00);
    expect(statement.statementSource, StatementSource.typed);
  });

  test('a statement figure from an older cycle is not used', () async {
    final app = await seeded();
    final card = app.accounts.first;
    final calculated = app.getCreditCardStatement(card);
    final old = DateTime(calculated.statementDate!.year - 1, 1, 1);

    await app.setCardStatement(
        account: card, amount: 999, closedOn: old, source: StatementSource.typed);
    await app.load();

    final statement = app.getCreditCardStatement(app.accounts.first);
    expect(statement.statementSource, StatementSource.calculated);
    expect(statement.statementBalance, isNot(999));
  });

  test('a refund is written as money coming back, and never twice', () async {
    final app = await seeded();
    // A category the refund can land in, the same bucket the charges use -
    // not the system transfer category, which would make the entry a transfer.
    final spendCat =
        app.categories.firstWhere((c) => c.id != 'sys_transfer');
    app.updateSetting('bankDefaultCategory', spendCat.id);

    final m = await store(app,
        'CIB: Refund of EGP 250.00 on card ending 4821 at CARREFOUR on 22/12');

    expect(m.parse?.kind, BankMessageKind.refund,
        reason: 'a refund is money returned, not a payment he made');
    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.refundWritten);
    expect(app.transactions.length, 1);
    expect(app.accounts.first.balance, -250.0,
        reason: 'the card owes 250 less than it did');

    // The same refund again, as a second scan of the same message would send
    // it. It links to the entry already there and writes nothing.
    final again = await store(app,
        'CIB: Refund of EGP 250.00 on card ending 4821 at CARREFOUR on 22/12',
        id: 'sms:2');
    final second = await app.decideBankMessage(again, accept: true);

    expect(second, BankDecision.alreadyRecorded);
    expect(app.transactions.length, 1, reason: 'one refund, one entry');
    expect(app.accounts.first.balance, -250.0,
        reason: 'the card must not be credited twice for one refund');
  });

  test('a payment with no source account asks instead of inventing one',
      () async {
    final app = await seeded();
    final m = await store(app,
        'CIB: Payment received EGP 300.00 on card ending 4821. Thank you.');

    expect(m.parse?.kind, BankMessageKind.payment);
    final outcome = await app.decideBankMessage(m, accept: true);

    expect(outcome, BankDecision.needsDestination,
        reason: 'the message names the card, never the account it came from');
    expect(app.transactions, isEmpty);
    expect(app.accounts.first.balance, -500.0);
    expect(app.bankMessages.first.isPending, isTrue);
  });

  test('a payment he places is a transfer onto the card, and never twice',
      () async {
    final app = await seeded();
    await app.addAccount(Account(
      id: 'bank1',
      name: 'CIB Current',
      type: 'bank',
      balance: 5000,
      currency: 'EGP',
      colorValue: 0xFF1565C0,
    ));
    await app.load();

    final m = await store(app,
        'CIB: Payment received EGP 300.00 on card ending 4821. Thank you.');
    // What the edit screen saves when he picks the account it came from.
    await app.saveBankEdit(
        m,
        const BankDraft(
            accountId: 'bank1', toAccountId: 'card1', isTransfer: true));
    final edited = app.bankMessages.firstWhere((x) => x.id == m.id);

    final outcome = await app.decideBankMessage(edited, accept: true);
    expect(outcome, BankDecision.paymentWritten);
    expect(app.accountById('card1')!.balance, -200.0,
        reason: 'the card owes 300 less than it did');
    expect(app.accountById('bank1')!.balance, 4700.0,
        reason: 'the money left the account he named');

    // A second scan of the same payment links to the transfer already there.
    final again = await store(app,
        'CIB: Payment received EGP 300.00 on card ending 4821. Thank you.',
        id: 'sms:2');
    await app.saveBankEdit(
        again,
        const BankDraft(
            accountId: 'bank1', toAccountId: 'card1', isTransfer: true));
    final second = await app.decideBankMessage(
        app.bankMessages.firstWhere((x) => x.id == again.id),
        accept: true);

    expect(second, BankDecision.alreadyRecorded);
    expect(app.accountById('card1')!.balance, -200.0,
        reason: 'the card must not be paid twice for one payment');
    expect(app.accountById('bank1')!.balance, 4700.0);
  });

  test('the bank\'s minimum and due date are stored and read', () async {
    final app = await seeded();
    final m = await store(app,
        'CIB Credit Card statement for card ending 4821, period ending 25/12/2026. '
        'Total due EGP 7,420.50. Minimum due EGP 371.03. Due date 12/01/2027.');

    final outcome = await app.decideBankMessage(m, accept: true);
    expect(outcome, BankDecision.statementStored);

    final stored = app.accounts.first;
    expect(stored.statementMinimumDue, 371.03);
    expect(stored.statementDueDate, isNotNull);

    final statement = app.getCreditCardStatement(app.accounts.first);
    // The bank said 12 January; the card's own due day would have said the
    // 10th, and the bank's date is the one that is true.
    expect(statement.dueDate, DateTime(2027, 1, 12));
    expect(statement.minPaymentAmount, 371.03,
        reason: 'the bank stated the minimum, so the settings rule does not');
  });

  test('when the cycle moves, the bank\'s minimum and due date stop applying',
      () async {
    final app = await seeded();
    // A statement for the cycle before this one: stored, but not this card's
    // current statement.
    final m = await store(app,
        'CIB Credit Card statement for card ending 4821, period ending 25/11/2026. '
        'Total due EGP 7,420.50. Minimum due EGP 371.03. Due date 12/12/2026.');

    expect(await app.decideBankMessage(m, accept: true),
        BankDecision.statementStored);

    final statement = app.getCreditCardStatement(app.accounts.first);
    expect(statement.dueDate, DateTime(2027, 1, 10),
        reason: 'the card goes back to its own due day');
    expect(statement.minPaymentAmount, isNot(371.03),
        reason: 'and to its own minimum rule');
  });
}
