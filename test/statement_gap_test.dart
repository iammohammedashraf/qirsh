// The statement gap: the bank's figure against the app's, and the one tap that
// records the distance.
//
// He ruled it on Dec 28: when the statement's own figure and the app's figure
// disagree, show both, name the gap, and let one tap record it as a balance
// correction. Never automatic.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late AppProvider app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    await app.addAccount(Account(
      id: 'card1',
      name: 'CIB Credit',
      type: 'credit',
      balance: -1000,
      creditLimit: 5000,
      colorValue: 0xFF2E7D32,
      currency: 'EGP',
      statementDay: 1,
      dueDay: 20,
    ));
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  /// The statement date the app is working to right now.
  DateTime statementDate() =>
      app.getCreditCardStatement(app.accountById('card1')!).statementDate!;

  test('with nothing stated, there is no gap to show', () {
    final st = app.getCreditCardStatement(app.accountById('card1')!);
    expect(st.statedStatementBalance, isNull);
    expect(st.statementGap, isNull,
        reason: 'no statement figure means nothing to compare');
  });

  test('the gap is the statement figure minus the app own count', () async {
    await app.setCardStatement(
      account: app.accountById('card1')!,
      amount: 1200,
      closedOn: statementDate(),
      source: StatementSource.typed,
    );
    final st = app.getCreditCardStatement(app.accountById('card1')!);
    expect(st.statedStatementBalance, 1200);
    expect(st.computedStatementBalance, 1000,
        reason: 'the app counted the debt it holds');
    expect(st.statementGap, 200,
        reason: 'the statement asks for 200 more than the app counted');
    expect(st.statementBalance, 1200,
        reason: 'the statement figure is the one the card shows');
  });

  test('recording it moves the balance once, by the gap, and closes it',
      () async {
    await app.setCardStatement(
      account: app.accountById('card1')!,
      amount: 1200,
      closedOn: statementDate(),
      source: StatementSource.typed,
    );
    final before = app.accountById('card1')!.balance;
    final editsBefore = app.balanceEdits.length;

    await app.recordStatementGap('card1');

    expect(app.accountById('card1')!.balance, before - 200,
        reason: 'the debt grew by the gap the statement named');
    expect(app.balanceEdits.length, editsBefore + 1,
        reason: 'one correction row, the same one a hand-made edit leaves');
    final after = app.getCreditCardStatement(app.accountById('card1')!);
    expect(after.statementGap, 0,
        reason: 'the app now counts what the statement says');

    // And a second tap does nothing: the gap is closed.
    await app.recordStatementGap('card1');
    expect(app.balanceEdits.length, editsBefore + 1,
        reason: 'nothing left to record, so nothing is written');
  });

  test('when they agree, the tap writes nothing', () async {
    await app.setCardStatement(
      account: app.accountById('card1')!,
      amount: 1000,
      closedOn: statementDate(),
      source: StatementSource.typed,
    );
    final before = app.accountById('card1')!.balance;
    final editsBefore = app.balanceEdits.length;
    await app.recordStatementGap('card1');
    expect(app.accountById('card1')!.balance, before);
    expect(app.balanceEdits.length, editsBefore);
  });
}
