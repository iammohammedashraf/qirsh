// A month with income and no expenses has no top spending category. The slide
// used to name one - "Other", with an empty amount and 0.0% of nothing under
// it - and the receipt printed "Other (Nothing)" as though that were a row of
// the statement.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:drift/native.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/wrapped_screen.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/utils/numerals.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    Numerals.setLanguageCode(null);
    await db.close();
  });

  testWidgets('a month with no spending states the absence, on both slides',
      (tester) async {
    await _pumpWrapped(tester, incomeOnly: true);

    // Slide 2, the top category.
    await _forward(tester);
    final topCategory = _drawn(tester);
    expect(topCategory, contains('You had no spending this month.'));
    expect(topCategory, isNot(contains('Your top spending category was')));
    expect(topCategory, isNot(contains('Other')));
    expect(topCategory, isNot(contains('0.0% of your total spending')));

    // Slides 3 and 4, then the receipt.
    await _forward(tester);
    await _forward(tester);
    await _forward(tester);
    final receipt = _drawn(tester);
    expect(receipt, contains('Top Category'));
    expect(receipt, isNot(contains('Other (Nothing)')));
    expect(receipt, isNot(contains('Other (')));
  });

  testWidgets('a month with spending still names the category and its share',
      (tester) async {
    await _pumpWrapped(tester, incomeOnly: false);
    await _forward(tester);
    final topCategory = _drawn(tester);
    expect(topCategory, contains('Your top spending category was'));
    expect(topCategory, isNot(contains('You had no spending this month.')));
    expect(topCategory, contains('% of your total spending'));
  });
}

String _drawn(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .join('\n');

Future<void> _forward(WidgetTester tester) async {
  final forward =
      tester.getCenter(find.byType(WrappedScreen)) + const Offset(100, 0);
  await tester.tapAt(forward);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pumpWrapped(WidgetTester tester,
    {required bool incomeOnly}) async {
  final app = AppProvider();
  final month = DateTime(2026, 8, 1);
  app.accounts.clear();
  app.accounts.add(Account(
    id: 'acc1',
    name: 'Checking',
    type: 'bank',
    balance: 5000.0,
    currency: 'USD',
    colorValue: 0xFF1E88E5,
  ));
  app.categories.clear();
  app.categories.add(AppCategory(
    id: 'cat_dining',
    name: 'Dining',
    type: 'expense',
    colorValue: 0xFFE65100,
  ));
  app.settings.currency = 'USD';
  app.transactions.clear();
  app.transactions.add(AppTransaction(
    id: 'tx1',
    type: 'income',
    amount: 3000.0,
    description: 'Paycheck',
    accountId: 'acc1',
    categoryId: '',
    date: DateTime(2026, 8, 1, 10, 0),
    currency: 'USD',
  ));
  if (!incomeOnly) {
    app.transactions.add(AppTransaction(
      id: 'tx2',
      type: 'expense',
      amount: 250.0,
      description: 'Fancy Dinner',
      accountId: 'acc1',
      categoryId: 'cat_dining',
      date: DateTime(2026, 8, 14, 20, 0),
      currency: 'USD',
    ));
  }

  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
    value: app,
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: WrappedScreen(initialMonth: month),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}
