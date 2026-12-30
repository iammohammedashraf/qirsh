// The habit slide congratulated a reader who spent on every day of the month:
// "You achieved 0 days with zero expenses. Outstanding financial discipline!"
// Only English and Arabic could say otherwise, and only Arabic did, so ten
// languages praised a month with no discipline in it at all.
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

  testWidgets('a month spent on every day is not congratulated', (tester) async {
    await _pumpHabit(tester, spentDays: 31, language: 'en');
    final drawn = _drawn(tester);
    expect(drawn, contains('No day this month went without spending.'));
    expect(drawn, isNot(contains('Outstanding financial discipline')));
    expect(drawn, isNot(contains('You achieved 0 days')));
  });

  testWidgets('the same month in Arabic says it too', (tester) async {
    await _pumpHabit(tester, spentDays: 31, language: 'ar');
    final drawn = _drawn(tester);
    expect(drawn, contains('لم يُسجَّل أي يوم بدون إنفاق.'));
    expect(drawn, isNot(contains('انضباط مالي استثنائي')));
  });

  testWidgets('a month with a zero-spend day states the count and its share',
      (tester) async {
    await _pumpHabit(tester, spentDays: 30, language: 'en');
    final drawn = _drawn(tester);
    // The slide states the habit and its number. The sentence that used to
    // congratulate him on the number it had just printed is gone, so the
    // count and its share of the month are what is left to check.
    expect(drawn, contains('Zero-Spend Days'));
    expect(drawn, contains('of 31 days with zero spend'));
    expect(drawn, isNot(contains('Outstanding financial discipline')));
    expect(drawn, isNot(contains('No day this month went without spending.')));
  });
}

String _drawn(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .join('\n');

Future<void> _pumpHabit(WidgetTester tester,
    {required int spentDays, required String language}) async {
  Numerals.setLanguageCode(language);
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
  for (var d = 1; d <= spentDays; d++) {
    app.transactions.add(AppTransaction(
      id: 't$d',
      type: 'expense',
      amount: 10.0,
      description: 'Lunch',
      accountId: 'acc1',
      categoryId: 'cat_dining',
      date: DateTime(2026, 8, d, 12, 0),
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
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: WrappedScreen(initialMonth: month),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  final forward = tester.getCenter(find.byType(WrappedScreen)) +
      Offset(language == 'ar' ? -100 : 100, 0);
  for (var i = 0; i < 3; i++) {
    await tester.tapAt(forward);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
}
