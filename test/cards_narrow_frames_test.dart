// The Cards tab at 320dp, the narrowest screen the app is drawn on, for the
// before/after pair on the card face's figures.
//
// On the fixed branch this fails on any overflow. On the branch before the fix
// it would fail for the same reason, so the "before" frame is taken with the
// overflow error swallowed on purpose: the frame is the evidence of the defect,
// and the stripes are the defect.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/accounts_screen.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

final bool _before = Platform.environment['FRAME_STATE'] == 'before';

Future<AppProvider> _seed() async {
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 26400,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));
  await app.addAccount(Account(
    id: 'acc_card',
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
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  return app;
}

Widget _app(AppProvider app, Widget child, String lang) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(surface: TestSurface.dark, amoled: true),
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

  for (final lang in ['en', 'ar']) {
    testWidgets('The card face at 320dp ($lang)', (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      // 320dp wide, at the same 3x the phone draws at.
      tester.view.physicalSize = const Size(960, 1706);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await _seed();
      ServiceLocalizations.setLanguageCode(lang);
      Numerals.setStyle(null);
      Numerals.setLanguageCode(lang);
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
      addTearDown(() => Numerals.setLanguageCode('en'));

      // Only the "before" frame swallows the overflow: it is the subject.
      final previous = FlutterError.onError;
      if (_before) FlutterError.onError = (_) {};

      await tester.pumpWidget(_app(app, const AccountsScreen(), lang));
      await settle(tester);
      final l10n =
          AppLocalizations.of(tester.element(find.byType(AccountsScreen)))!;
      await tester.tap(find.text(l10n.accounts_tabCards));
      await settle(tester);

      await captureFrame(
          tester, 'cards-narrow-${_before ? 'before' : 'after'}-$lang');

      FlutterError.onError = previous;
    });
  }
  // A phone of ordinary width, so the pair at 320dp can be checked against the
  // shape the card is supposed to have.
  for (final lang in ['en', 'ar']) {
    testWidgets('The card face at 390dp ($lang)', (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await _seed();
      ServiceLocalizations.setLanguageCode(lang);
      Numerals.setStyle(null);
      Numerals.setLanguageCode(lang);
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
      addTearDown(() => Numerals.setLanguageCode('en'));

      await tester.pumpWidget(_app(app, const AccountsScreen(), lang));
      await settle(tester);
      final l10n =
          AppLocalizations.of(tester.element(find.byType(AccountsScreen)))!;
      await tester.tap(find.text(l10n.accounts_tabCards));
      await settle(tester);

      await captureFrame(tester, 'cards-normal-$lang');
    });
  }
}
