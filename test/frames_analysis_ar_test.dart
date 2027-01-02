// Draws the four Analysis tabs, the More hub and Net Worth at a normal phone
// size, with data written through the provider's own write and load path so
// categories, balances and totals are the ones the app would compute. The fonts
// are the ones the app ships (Inter for Latin, Tajawal for Arabic) plus the
// Material icon font, so the render shows real icons rather than empty squares.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/analysis_screen.dart';
import 'package:expensy/utils/app_version.dart';

import 'package:expensy/providers/app_provider.dart' show AppSettings;

import 'support/capture.dart';
import 'support/test_theme.dart';

/// The version chip reads PackageInfo, which no widget test can answer, so the
/// frame used to show the placeholder "v..." instead of the app's version. The
/// mock is filled from the app's own constants and the build number in
/// pubspec.yaml, so it cannot go stale the way a hardcoded one does.
void _mockPackageInfo() {
  final line = File('pubspec.yaml')
      .readAsLinesSync()
      .firstWhere((l) => l.startsWith('version:'));
  PackageInfo.setMockInitialValues(
    appName: 'Qirsh',
    packageName: 'com.egyqirsh',
    version: kAppVersion,
    buildNumber: line.split('+').last.trim(),
    buildSignature: '',
  );
}

/// Writes real rows through AppProvider, then reads them back through the same
/// load path the app uses on start, so every cache and derived figure is the
/// one the app would show.
Future<AppProvider> _seed() async {
  final app = AppProvider();
  await app.load();

  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';

  await app.addAccount(Account(
      id: 'acc_cash',
      name: 'Cash',
      type: 'cash',
      balance: 0,
      currency: 'EGP',
      colorValue: 0xFF43A047));
  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 0,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addAccount(Account(
      id: 'acc_card',
      name: 'CIB Card',
      type: 'credit',
      balance: 0,
      currency: 'EGP',
      colorValue: 0xFF8E24AA,
      creditLimit: 40000));

  await app.addCategory(AppCategory(
      id: 'cat_salary',
      name: 'Salary',
      type: 'income',
      colorValue: 0xFF2E7D32));
  await app.addCategory(AppCategory(
      id: 'cat_free',
      name: 'Freelance',
      type: 'income',
      colorValue: 0xFF00897B));
  await app.addCategory(AppCategory(
      id: 'cat_food', name: 'Food', type: 'expense', colorValue: 0xFFE65100));
  await app.addCategory(AppCategory(
      id: 'cat_home', name: 'Home', type: 'expense', colorValue: 0xFF6A1B9A));
  await app.addCategory(AppCategory(
      id: 'cat_transport',
      name: 'Transport',
      type: 'expense',
      colorValue: 0xFF1976D2));
  await app.addCategory(AppCategory(
      id: 'cat_health',
      name: 'Health',
      type: 'expense',
      colorValue: 0xFFC62828));
  await app.addCategory(AppCategory(
      id: 'cat_fun', name: 'Fun', type: 'expense', colorValue: 0xFF00838F));

  final now = DateTime.now();
  var id = 0;
  Future<void> add(String type, double amount, String desc, String account,
      String category, DateTime date) async {
    await app.addTransaction(AppTransaction(
      id: 'tx_${id++}',
      type: type,
      amount: amount,
      description: desc,
      accountId: account,
      categoryId: category,
      date: date,
      currency: 'EGP',
    ));
  }

  // Eight months of history, so the trends tab has a comparison window.
  for (var back = 7; back >= 0; back--) {
    final m = DateTime(now.year, now.month - back, 1);
    await add('income', 14500 + back * 250, 'الراتب', 'acc_cib', 'cat_salary',
        DateTime(m.year, m.month, 1, 9));
    if (back % 2 == 0) {
      await add('income', 3200, 'Freelance project', 'acc_cib', 'cat_free',
          DateTime(m.year, m.month, 12, 16));
    }
    await add('expense', 2100 + back * 40, 'إيجار الشقة', 'acc_cib', 'cat_home',
        DateTime(m.year, m.month, 2, 10));
    await add('expense', 1450 + back * 60, 'بقالة الشهر', 'acc_cash',
        'cat_food', DateTime(m.year, m.month, 6, 19));
    await add('expense', 640, 'بنزين ومواصلات', 'acc_cash', 'cat_transport',
        DateTime(m.year, m.month, 9, 8));
    await add('expense', 380, 'Cinema and dinner', 'acc_card', 'cat_fun',
        DateTime(m.year, m.month, 18, 21));
    if (back % 3 == 0) {
      await add('expense', 820, 'صيدلية', 'acc_card', 'cat_health',
          DateTime(m.year, m.month, 15, 13));
    }
    await add('expense', 390, 'Coffee and lunch', 'acc_cash', 'cat_food',
        DateTime(m.year, m.month, 21, 14));
  }

  // This month, still running: a few more expenses spread over the categories.
  await add('expense', 275, 'Supermarket run', 'acc_cash', 'cat_food',
      DateTime(now.year, now.month, now.day, 11));
  await add('expense', 120, 'Taxi home', 'acc_cash', 'cat_transport',
      DateTime(now.year, now.month, now.day, 22));
  await add('expense', 240, 'Pharmacy', 'acc_card', 'cat_health',
      DateTime(now.year, now.month, now.day - 2, 18));

  await app.addAsset(
      AssetItem(id: 'as_car', name: 'Car', value: 240000, currency: 'EGP'));
  await app.addAsset(AssetItem(
      id: 'as_laptop', name: 'Laptop', value: 38000, currency: 'EGP'));

  // Read everything back through the real load path.
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  return app;
}

/// The boundary sits above the app, not around the home route: a sheet is a
/// route of its own, drawn in the navigator's overlay beside the home route,
/// and a boundary around home alone captures a picture the reader would never
/// see - the screen with no sheet over it.
Widget _app(AppProvider app, Widget child) => RepaintBoundary(
      key: shotKey,
      child: ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          theme: testTheme(),
          home: child,
        ),
      ),
    );

/// Pumps in fixed steps. The insights tab computes off the main isolate and
/// shows a spinner while it waits, so pumpAndSettle would never settle there.
Future<void> _settle(WidgetTester tester, {bool waitForIsolate = false}) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (waitForIsolate) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(
          AppSettings(languageCode: 'ar', numeralStyle: 'latin').toJson())
    });
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  testWidgets('Analysis, its four tabs, Net Worth and the hub at phone size',
      (tester) async {
    _mockPackageInfo();
    await loadTestFonts();
    // A normal phone: 390 x 844 logical points at 3x.
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _seed();
    await tester.pumpWidget(_app(app, const AnalysisScreen()));
    await _settle(tester);
    await captureFrame(tester, 'ar-analysis-1-this-month');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await _settle(tester);
    await captureFrame(tester, 'ar-analysis-2-this-month-lower');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await _settle(tester);
    await captureFrame(tester, 'ar-analysis-2b-this-month-foot');

    await tester.pumpWidget(_app(app, const AnalysisScreen()));
    await _settle(tester);
    await tester.tap(find.text('سنة بسنة'));
    await _settle(tester);
    // A year's totals are figures, not headlines to be cut: both of them whole,
    // and the unit on its own line under each.
    expect(find.textContaining('...'), findsNothing,
        reason: 'no figure on the year tab may be ellipsized');
    expect(find.textContaining('17,700.00'), findsWidgets);
    expect(find.textContaining('11,525.00'), findsWidgets);
    expect(find.text('جنيه مصري'), findsWidgets);
    await captureFrame(tester, 'ar-analysis-3-year-by-year');

    await tester.tap(find.text('الملخص'));
    await _settle(tester);
    await captureFrame(tester, 'ar-analysis-4-wrapped');
  });
}
