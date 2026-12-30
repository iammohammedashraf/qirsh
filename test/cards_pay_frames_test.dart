// The Cards tab, for the before/after pair: where the pay action sits on a
// card's panel. Nothing here asserts a design; it draws the panel as the code
// on this branch draws it, so the two frames can be put side by side.
import 'dart:convert';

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
import 'package:expensy/widgets/shared_widgets.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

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
    testWidgets('The card panel and its pay action ($lang)', (tester) async {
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
      // No scrolling at all. A drag - or a jump to the end - stops at a
      // different place once the panel is shorter, so the pair would differ by
      // where the scroll landed as well as by the panel, and the card's title
      // row would show in one frame and be scrolled out of the other. From the
      // top of the deck both states show the same card, and the only thing that
      // differs is the panel underneath it.
      await captureFrame(tester, 'cards-pay-$lang');

      // The Add button and the panel's last row: the row is gone, so the
      // button must sit clear of everything the panel draws.
      final pay = find.byKey(const Key('cardPanelPay'));
      final fab = find.byType(ExpandableFab);
      expect(pay, findsOneWidget);
      expect(fab, findsOneWidget);
      expect(tester.getRect(fab).top,
          greaterThan(tester.getRect(pay).bottom),
          reason: 'the Add button sits clear of the panel');

      // 360dp, the narrowest phone this app is drawn for: the chip and the
      // action share the row there too, and an overflow fails the test rather
      // than a frame.
      tester.view.physicalSize = const Size(1080, 1920);
      addTearDown(tester.view.resetPhysicalSize);
      await settle(tester);
      expect(pay, findsOneWidget);
      await captureFrame(tester, 'cards-pay-$lang-narrow');
    });
  }
}
