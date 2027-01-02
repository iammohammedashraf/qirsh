// The reconcile sheet takes the balance he has, and shows the difference it is
// about to write. It used to chase the sum of the transactions, which moves
// with the correction it writes, so it never settled.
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
import 'package:expensy/widgets/reconcile_sheet.dart';

import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late AppProvider app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    await initializeDateFormatting('en');
    app = AppProvider();
    await app.addAccount(Account(
        id: 'debitz',
        name: 'Debit',
        type: 'debit',
        balance: -8000,
        colorValue: 0xFF1E88E5,
        currency: 'EGP'));
    await app.addTransaction(AppTransaction(
        id: 'tx_one',
        type: 'expense',
        amount: 30,
        description: 'A',
        accountId: 'debitz',
        categoryId: 'cw_food_grocery',
        date: DateTime(2026, 12, 20),
        currency: 'EGP'));
  });

  tearDown(() async => db.close());

  testWidgets('the figure is his, prefilled, and one apply hands it back',
      (tester) async {
    double? handed;
    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(surface: TestSurface.light),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  final acc = app.accountById('debitz')!;
                  handed = await showReconcileSheet(ctx, acc);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // The field opens on the stored balance, not on the transactions' sum.
    final stored = app.accountById('debitz')!.balance;
    expect(find.byKey(const Key('reconcileHero')), findsOneWidget);
    // It opens on the stored balance, so there is nothing to write yet: the
    // figure on the card is already the figure it would write.
    final opening = tester.widget<Text>(find.byKey(const Key('reconcileDifference')));
    expect(opening.data, 'Matches its transactions',
        reason: 'the sheet did not open on the stored balance');

    // The transactions are still on the card, as information.
    expect(find.byKey(const Key('reconcileComputed')), findsOneWidget);

    // He types the balance he actually has.
    await tester.tap(find.text('C'));
    await tester.pumpAndSettle();
    for (final k in ['4', '2', '0', '0']) {
      await tester.tap(find.text(k).last);
      await tester.pumpAndSettle();
    }

    // The difference it is about to write follows the figure.
    final diff = tester.widget<Text>(find.byKey(const Key('reconcileDifference')));
    final expected = 4200 - stored;
    // The difference is printed as money, so the digits carry the grouping and
    // the minus the app writes them with; what matters is that it is the
    // distance from the stored balance to his figure, not the sum.
    final digits = (diff.data ?? '').replaceAll(RegExp(r'[^0-9.]'), '');
    final printed = double.tryParse(digits);
    expect(printed, isNotNull, reason: 'no figure in the difference line');
    expect(printed, closeTo(expected.abs(), 0.5),
        reason: 'the difference is not the distance to his figure');

    await tester.tap(find.byKey(const Key('reconcileApply')));
    await tester.pumpAndSettle();
    expect(handed, closeTo(4200, 0.01),
        reason: 'the sheet did not hand back the figure he typed');
  });
}
