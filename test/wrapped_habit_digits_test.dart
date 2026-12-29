// The habit slide's big figure and the receipt's zero-spend row, drawn on an
// Arabic app. Both printed the raw int, so an Arabic reader saw 12 and 12 / 31
// in Western digits on a screen whose every other figure is Arabic-Indic.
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
    Numerals.setLanguageCode('ar');
  });

  tearDown(() async {
    Numerals.setLanguageCode(null);
    await db.close();
  });

  testWidgets('the habit figure and the receipt row write Arabic-Indic digits',
      (tester) async {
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

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WrappedScreen(initialMonth: month),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // An Arabic app draws right to left, so the forward tap is the left side.
    final forward =
        tester.getCenter(find.byType(WrappedScreen)) + const Offset(-100, 0);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(forward);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final data = app.getWrappedData(month);
    final days = Numerals.count(data.zeroSpendDays);
    final of = Numerals.count(data.totalDaysInMonth);

    // Slide 4, the habit: the big figure is the count itself.
    expect(days, matches(RegExp(r'^[٠-٩]+$')),
        reason: 'the count formats to Arabic-Indic digits');
    expect(_drawn(tester), contains(days),
        reason: 'the habit figure is the month\'s zero-spend count, in Arabic');
    expect(_latinDigitsInFigures(tester), isEmpty,
        reason: 'no figure on the habit slide is written in Western digits');

    // Slide 5, the receipt: the zero-spend row is "n / m".
    await tester.tapAt(forward);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_drawn(tester), contains('$days / $of'),
        reason: 'the receipt row is the count over the month\'s days');
    expect(_latinDigitsInFigures(tester), isEmpty,
        reason: 'no figure on the receipt slide is written in Western digits');
  });
}

/// Every string the screen draws, joined.
String _drawn(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .join('\n');

/// The drawn strings that carry a Western digit. Amounts are drawn through
/// formatAmount and are Arabic-Indic here too, so any Latin digit is a figure
/// that skipped the numeral formatter.
List<String> _latinDigitsInFigures(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .where((s) => RegExp(r'[0-9]').hasMatch(s))
    .toList();
