// The gam3ya log sheet on the entry card, in both languages.
//
// Same harness as the confirm-payment sheet's frames, deliberately: that pair
// draws Arabic-Indic digits correctly, and a frame drawn through a different
// harness that prints boxes is telling us about the harness, not the app.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/widgets/gam3ya_sheets.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/test_theme.dart';

Future<AppProvider> _seed(String lang) async {
  SharedPreferences.setMockInitialValues({
    'settings': jsonEncode({'languageCode': lang}),
  });
  AppDatabase.setInstanceForTesting(AppDatabase(NativeDatabase.memory()));
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  await app.addAccount(Account(
      id: 'acc_bank',
      name: 'CIB',
      type: 'bank',
      balance: 12000,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addGam3ya(Gam3ya(
    id: 'gam',
    name: 'Family circle',
    monthlyAmount: 2000,
    durationMonths: 10,
    startDate: DateTime(2026, 3, 1),
    monthsPaid: 3,
    accountId: 'acc_bank',
    currency: 'EGP',
    memberCount: 10,
  ));
  return app;
}

Widget _app(AppProvider app, String lang) => RepaintBoundary(
      key: shotKey,
      child: ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(),
          home: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> open(WidgetTester tester, String lang) async {
    useFrameLocale(lang);
    addTearDown(clearFrameLocale);
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = await _seed(lang);
    await tester.pumpWidget(_app(app, lang));
    await settle(tester);
    final ctx = tester.element(find.byType(Scaffold));
    showGam3yaLogSheet(ctx,
        circle: app.gam3yas.first, mode: Gam3yaSheetMode.pay, index: 0);
    await settle(tester);
  }

  testWidgets('the gam3ya log sheet, English', (tester) async {
    await open(tester, 'en');
    expect(find.byKey(const Key('gam3yaSave')), findsOneWidget);
    expect(find.byKey(const Key('gam3yaPayoutFee')), findsOneWidget,
        reason: 'a window that records money offers the fee');
    await captureFrame(tester, 'gam3ya-card-1-en',
        onStage: find.byKey(const Key('gam3yaSave')));
  });

  testWidgets('the same sheet in Arabic', (tester) async {
    await open(tester, 'ar');
    await captureFrame(tester, 'gam3ya-card-2-ar',
        onStage: find.byKey(const Key('gam3yaSave')));
  });
}
