// Frames for the dashboard l10n slices: the surfaces whose words move from the
// substring table to record keys. Not committed - it exists to prove the app
// still says what it said, in both languages, before and after a slice.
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
        homeLayout: const ['spent:m'],
      );
    provider.accounts = [
      Account(
          id: 'acc-1',
          name: 'CIB',
          type: 'bank',
          balance: 5000,
          colorValue: 0xFF2A9D8F),
    ];
    provider.transactions = [
      AppTransaction(
          id: 't1',
          type: 'expense',
          amount: 100,
          description: 'x',
          accountId: 'acc-1',
          categoryId: 'cat_food',
          date: DateTime(2026, 12, 2)),
    ];
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  // The boundary wraps the whole app, not the home route: a sheet is pushed
  // into the navigator's overlay, which sits above the route.
  Widget harness(Widget child, Locale locale) => RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      );

  Future<void> frames(WidgetTester tester, String prefix) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    for (final locale in const [Locale('en'), Locale('ar')]) {
      final tag = locale.languageCode;
      await tester.pumpWidget(harness(const HomeDashboard(editing: true), locale));
      await settle(tester);
      await captureFrame(tester, '$prefix-edit-$tag');
      // The gallery sheet: the add-widget button in edit mode.
      final add = find.widgetWithText(
          FilledButton, locale.languageCode == 'ar' ? 'إضافة ودجت' : 'Add widget');
      if (add.evaluate().isNotEmpty) {
        await tester.tap(add.first);
        await settle(tester);
        await captureFrame(tester, '$prefix-gallery-$tag');
        // The gallery is a list: its rows below the fold were never evidence.
        // Scroll to the end and capture what the screen actually says there.
        final sc = find.byType(Scrollable);
        if (sc.evaluate().isNotEmpty) {
          final pos = tester.state<ScrollableState>(sc.last).position;
          if (pos.maxScrollExtent > 0) {
            await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
            await settle(tester);
            await captureFrame(tester, '$prefix-galleryend-$tag');
          }
        }
        await tester.tapAt(const Offset(5, 5));
        await settle(tester);
      }
    }
  }

  testWidgets('dashboard frames before and after a slice', (tester) async {
    final prefix = const String.fromEnvironment('FRAME_PREFIX', defaultValue: 'dash');
    await frames(tester, prefix);
  });
}
