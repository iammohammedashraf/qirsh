// Draws Settings at phone size, and keeps the pixels in build/screenshots.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/lab_screen.dart';
import 'package:expensy/screens/settings_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:expensy/utils/app_version.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

// The settings rows live on the More screen now. This wraps them in a scroll so
// a test can still render them on their own, without a second screen class.
Widget _settingsPage() => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 60),
        child: const SettingsBody(),
      ),
    );




Future<AppProvider> _seed() async {
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  app.settings.userName = 'Mohamed Ashraf';

  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  app.settings.userName = 'Mohamed Ashraf';
  return app;
}

Widget _app(AppProvider app, Widget child) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: RepaintBoundary(key: shotKey, child: child),
      ),
    );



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
    AppDatabase.setInstanceForTesting(null);
  });

  testWidgets('Settings at phone size', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Qirsh',
      packageName: 'com.egyqirsh',
      version: kAppVersion,
      buildNumber: File('pubspec.yaml')
          .readAsLinesSync()
          .firstWhere((l) => l.startsWith('version:'))
          .split('+')
          .last
          .trim(),
      buildSignature: '',
    );
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _seed();
    await tester.pumpWidget(_app(app, _settingsPage()));
    await settle(tester);
    await captureFrame(tester, 'settings-1-top');
  });

  testWidgets('the Settings page opens the Lab, and the Lab is not empty',
      (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _seed();
    await tester.pumpWidget(_app(app, _settingsPage()));
    await settle(tester);

    // The route exists on the page he actually uses, not only in the Lab's own
    // test: the row is what makes the page reachable at all.
    final row = find.byKey(const Key('openLab'));
    await tester.scrollUntilVisible(row, 300,
        scrollable: find.byType(Scrollable).first);
    await settle(tester, steps: 6);
    expect(row, findsOneWidget,
        reason: 'Settings has no row that opens the Lab');

    await tester.tap(row);
    await settle(tester, steps: 10);
    expect(find.byType(LabScreen), findsOneWidget);
    // And it did not open onto an empty page: the thing it was deferred for.
    expect(find.byKey(const Key('labItem-bank_reader')), findsOneWidget,
        reason: 'the Lab opened with no feature listed in it');
  });
}
