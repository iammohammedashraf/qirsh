// The entry form's shape after the account moved out of the amount card.
//
// A frame with the keypad up shows the card and hides the rows under it, which
// is exactly the picture that cannot prove where the account went. These two
// draw the form with the pad put away, in both languages, so the account row
// is in the frame and beside the gam3ya sheet's rows.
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
import 'package:expensy/screens/add_transaction_screen.dart';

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
  await app.addCategory(AppCategory(
      id: 'cat_food',
      name: 'Food',
      nameAr: 'طعام',
      type: 'expense',
      colorValue: 0xFFFFA726));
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
          home: const AddTransactionScreen(initialType: 'expense'),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final lang in const ['ar', 'en']) {
    testWidgets('the entry form with the pad away, rows visible ($lang)',
        (tester) async {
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

      // The account row is a row of the form, and the card above it no longer
      // holds it: this is the assertion the frame is drawn to show.
      expect(find.byKey(const Key('entryAccountInline')), findsOneWidget);

      await tester.tap(find.byKey(const Key('keyboardToggle')));
      await settle(tester);

      await captureFrame(tester, 'entry-shape-1-$lang-rows');
    });
  }
}
