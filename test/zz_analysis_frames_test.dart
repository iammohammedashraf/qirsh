// Frames for the Analysis tabs. Not committed.
import 'package:drift/native.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/analysis_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadTestFonts();
  });

  late AppDatabase db;
  late AppProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    provider = AppProvider();
    provider.settings = AppSettings(periodType: 'month');
    provider.accounts = [
      Account(id: 'acc-1', name: 'CIB', type: 'bank', balance: 5000, colorValue: 0xFF2A9D8F),
    ];
    provider.categories = [
      AppCategory(id: 'cat_food', name: 'Food', colorValue: 0xFFE76F51, type: 'expense'),
      AppCategory(id: 'cat_pay', name: 'Salary', colorValue: 0xFF2A9D8F, type: 'income'),
    ];
    provider.transactions = [
      AppTransaction(id: 't1', type: 'expense', amount: 120, description: 'Lunch', accountId: 'acc-1', categoryId: 'cat_food', date: DateTime(2026, 12, 3)),
      AppTransaction(id: 't2', type: 'expense', amount: 340, description: 'Groceries', accountId: 'acc-1', categoryId: 'cat_food', date: DateTime(2026, 12, 5)),
      AppTransaction(id: 't3', type: 'income', amount: 9000, description: 'Salary', accountId: 'acc-1', categoryId: 'cat_pay', date: DateTime(2026, 12, 1)),
    ];
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Widget harness(Locale locale, int tab) => RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: testTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: AnalysisScreen(initialTab: tab),
          ),
        ),
      );

  testWidgets('analysis tab frames', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final prefix = const String.fromEnvironment('FRAME_PREFIX', defaultValue: 'an');
    final tab = int.parse(const String.fromEnvironment('TAB', defaultValue: '0'));
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final tag = locale.languageCode;
      await tester.pumpWidget(harness(locale, tab));
      await settle(tester);
      await captureFrame(tester, '$prefix-tab$tab-$tag');
    }
  });
}
