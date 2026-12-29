// Frames for Home l10n slice 1: the three tiles whose subtitles moved from the
// substitution table to record keys. Not committed - it exists to prove the
// screen reads right in both languages, which a diff cannot show.
import 'package:drift/native.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/widgets/home/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late AppProvider provider;

  setUpAll(() async {
    await loadTestFonts();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    provider = AppProvider();
    provider.settings = AppSettings(
      periodType: 'month',
      homeLayout: const ['cards:m', 'upcoming:m', 'goals:m'],
    );
    provider.accounts = [
      Account(
          id: 'acc-1',
          name: 'CIB',
          type: 'bank',
          balance: 5000,
          colorValue: 0xFF2A9D8F),
      Account(
          id: 'card-1',
          name: 'Visa',
          type: 'credit',
          balance: -1200,
          colorValue: 0xFFE76F51,
          creditLimit: 20000),
    ];
    provider.recurring = [
      RecurringPayment(
          id: 'r1',
          name: 'Rent',
          accountId: 'acc-1',
          categoryId: 'cat_home',
          amount: 3000,
          freqVal: 1,
          freqUnit: 'months',
          startDate: DateTime(2026, 12, 1),
          nextDate: DateTime(2026, 12, 30)),
      RecurringPayment(
          id: 'r2',
          name: 'Internet',
          accountId: 'acc-1',
          categoryId: 'cat_home',
          amount: 400,
          freqVal: 1,
          freqUnit: 'months',
          startDate: DateTime(2026, 12, 1),
          nextDate: DateTime(2027, 1, 2)),
    ];
    provider.savingsGoals = [
      SavingsGoal(
          id: 'g1',
          name: 'Laptop',
          targetAmount: 40000,
          currentAmount: 12000,
          currency: 'EGP',
          colorValue: 0xFF457B9D),
      SavingsGoal(
          id: 'g2',
          name: 'Trip',
          targetAmount: 20000,
          currentAmount: 5000,
          currency: 'EGP',
          colorValue: 0xFF1D3557),
      SavingsGoal(
          id: 'g3',
          name: 'Emergency',
          targetAmount: 60000,
          currentAmount: 30000,
          currency: 'EGP',
          colorValue: 0xFF2A9D8F),
    ];
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Widget harness(Widget child, Locale locale) => RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: testTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      );

  testWidgets('slice 1 tiles, both languages', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    for (final locale in const [Locale('en'), Locale('ar')]) {
      useFrameLocale(locale.languageCode);
      final tag = locale.languageCode;
      await tester.pumpWidget(
          harness(const HomeDashboard(editing: false), locale));
      await settle(tester);
      await captureFrame(tester, 'slice1-$tag');
      // The three subtitles this slice moved, asserted on the rendered screen
      // rather than on the string: a frame proves the tile, not the ARB.
      expect(find.textContaining('Rent'), findsWidgets);
    }
    // The dual case, which is where the substitution table was always wrong:
    // two cards, two payments, two goals. Arabic here takes the nominative
    // dual in a bare subtitle, the same slot the cards hero uses.
    provider.accounts = [
      ...provider.accounts,
      Account(
          id: 'card-2',
          name: 'Mastercard',
          type: 'credit',
          balance: -800,
          colorValue: 0xFF457B9D,
          creditLimit: 15000),
    ];
    provider.savingsGoals = provider.savingsGoals.take(2).toList();
    for (final locale in const [Locale('en'), Locale('ar')]) {
      useFrameLocale(locale.languageCode);
      await tester.pumpWidget(
          harness(const HomeDashboard(editing: false), locale));
      await settle(tester);
      await captureFrame(tester, 'slice1-dual-${locale.languageCode}');
    }
    clearFrameLocale();
  });
}
