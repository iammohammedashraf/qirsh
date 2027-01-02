// The confirm-payment sheet on the entry card, in both languages.
//
// It used to be a title floating over a figure, two bordered date and time
// cards of its own, a wall of account chips and a fee chip stranded above the
// buttons. This draws the one card it is now: the figure with the plan's name
// over it, the faded date and time line inside the card, the account as a
// single row that opens the picker, and the fee chip under the amount.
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
import 'package:expensy/widgets/payment_sheets.dart';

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
  await app.addAccount(Account(
      id: 'acc_wallet',
      name: 'VF Cash',
      type: 'wallet',
      balance: 900,
      currency: 'EGP',
      colorValue: 0xFFE53935));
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
    showPaymentConfirmSheet(ctx,
        skip: false,
        summary: 'Car Service · 175.50 EGP',
        initial: DateTime(2027, 1, 2, 21, 40),
        choice: PayChoice('acc_bank'));
    await settle(tester);
  }

  testWidgets('the confirm sheet is one card, English', (tester) async {
    await open(tester, 'en');
    expect(find.text('Confirm payment'), findsOneWidget);
    expect(find.text('Car Service'), findsWidgets);
    expect(find.byKey(const Key('payConfirmFee')), findsOneWidget);
    await captureFrame(tester, 'pay-confirm-1-en',
        onStage: find.byKey(const Key('payConfirmBtn')));
  });

  testWidgets('the same sheet in Arabic', (tester) async {
    await open(tester, 'ar');
    await captureFrame(tester, 'pay-confirm-2-ar',
        onStage: find.byKey(const Key('payConfirmBtn')));
  });
}
