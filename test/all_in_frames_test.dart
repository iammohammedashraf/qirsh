// Frames for 1.22.25.0.194 "All In": the bill split and the gam3ya log sheet,
// both on the entry card, on the ground the phone is actually on.
//
// The surface is dark with AMOLED, at the device's real height, because that is
// where a card's fade and a pinned action are visible at all: a light ground
// hides the one and a short viewport hides the other.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:expensy/widgets/gam3ya_sheets.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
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
      id: 'acc_cash',
      name: 'Cash',
      type: 'cash',
      balance: 1200,
      currency: 'EGP',
      colorValue: 0xFF66BB6A));
  await app.addGam3ya(Gam3ya(
    id: 'gam_set',
    name: 'Family circle',
    monthlyAmount: 2000,
    durationMonths: 10,
    startDate: DateTime(2026, 3, 1),
    monthsPaid: 3,
    turnMonth: 5,
    turnMonthSet: true,
    accountId: 'acc_cib',
    currency: 'EGP',
    memberCount: 10,
  ));
  return app;
}

Widget _wrap(AppProvider app, String lang, Widget home) => RepaintBoundary(
      key: shotKey,
      child: ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(surface: TestSurface.dark, amoled: true),
          home: home,
        ),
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
    testWidgets('Gam3ya log sheet on the card ($lang)', (tester) async {
      // The language goes in before the fonts are loaded: a font set picked
      // for English draws Arabic-Indic digits as empty boxes, which reads as
      // a broken app when it is a broken harness.
      useFrameLocale(lang);
      addTearDown(clearFrameLocale);
      await loadTestFonts();
      final app = await _seed();
      Numerals.setLanguageCode(lang);
      ServiceLocalizations.setLanguageCode(lang);
      addTearDown(() => Numerals.setLanguageCode('en'));
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrap(
        app,
        lang,
        Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: TextButton(
                onPressed: () => showGam3yaLogSheet(
                  ctx,
                  circle: app.gam3yas.first,
                  mode: Gam3yaSheetMode.pay,
                  index: 0,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await settle(tester);
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.byKey(const Key('gam3yaSave')), findsOneWidget);
      await captureFrame(tester, 'gam3ya-log-dark-$lang',
          onStage: find.byKey(const Key('gam3yaSave')));

      // The tallest state: the card's own keypad under the rows.
      await tester.tap(find.byKey(const Key('gam3yaAmountTap')));
      await settle(tester);
      expect(find.byKey(const Key('gam3yaSave')), findsOneWidget,
          reason: 'the action stays pinned with the pad up');
      await captureFrame(tester, 'gam3ya-log-dark-$lang-keypad',
          onStage: find.byKey(const Key('gam3yaSave')));
    });
  }
}
