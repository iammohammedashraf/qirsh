// test/accounts_debit_branch_frames_test.dart
// Draws the Accounts screen with Mohamed's own shape - a CIB account and an NBE
// account, each with a debit card, plus a credit card - so the branch under
// each account can be looked at in both languages. Frames land in
// build/screenshots/round8-accounts-*.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/accounts_screen.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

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
  await app.addAccount(Account(
      id: 'acc_nbe',
      name: 'NBE',
      type: 'bank',
      balance: 12350,
      currency: 'EGP',
      colorValue: 0xFF00897B));
  await app.addAccount(Account(
      id: 'acc_debit_cib',
      name: 'CIB',
      type: 'debit',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5,
      linkedAccountId: 'acc_cib',
      cardNumberLast4: '2812'));
  await app.addAccount(Account(
      id: 'acc_debit_nbe',
      name: 'NBE',
      type: 'debit',
      balance: 12350,
      currency: 'EGP',
      colorValue: 0xFF00897B,
      linkedAccountId: 'acc_nbe',
      cardNumberLast4: '4417'));
  await app.addAccount(Account(
    id: 'acc_credit',
    name: 'CIB Credit',
    type: 'credit',
    balance: -7420.5,
    currency: 'EGP',
    colorValue: 0xFF8E24AA,
    cardHolderName: 'MOHAMED ASHRAF',
    cardNumberLast4: '4821',
    cardExpiry: '09/29',
    statementDay: 25,
    dueDay: 10,
    creditLimit: 60000,
  ));
  return app;
}

Widget _app(AppProvider app, String lang) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        builder: (context, nav) => RepaintBoundary(key: shotKey, child: nav!),
        home: const AccountsScreen(),
      ),
    );

Future<void> _capture(WidgetTester tester, String name) async {
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screenshots').createSync(recursive: true);
    File('build/screenshots/$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
  });
  expect(File('build/screenshots/$name.png').lengthSync(), greaterThan(20000));
}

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

  for (final lang in ['en', 'ar']) {
    testWidgets('Accounts with its debit cards folded under them ($lang)',
        (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ServiceLocalizations.setLanguageCode(lang);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));

      final app = await _seed();
      app.accountsTabNotifier.value = 0;
      await tester.pumpWidget(_app(app, lang));
      await settle(tester);
      await _capture(tester, 'round8-accounts-$lang');

      // The branch is on the frame, not only in the tree.
      expect(find.byKey(const ValueKey('debitBranch_acc_debit_cib')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('debitBranch_acc_debit_nbe')),
          findsOneWidget);
    });
  }
}
