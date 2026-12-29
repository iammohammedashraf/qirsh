// The Home tiles are built from a const spec list, so the spec carries the
// record's key and the word is read where it is drawn. This test is the guard
// on that: if a tile ever draws the key instead of the word, a header on the
// first screen of the app reads `position_savingsGoals` and nobody notices
// until a frame does. Reviewer finding 5086135666 on #277 raised exactly that,
// and it was wrong about the code - every tile call site passes the word - so
// the guard is here rather than a change to a line that was already right.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/home_screen.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

Widget _app(AppProvider app, String lang) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        home: const HomeScreen(),
      ),
    );

/// Keys the specs use for identity. None of them may reach the screen.
const _specKeys = [
  'position_netWorth',
  'pacing_dailyBudget',
  'accountsOverview_title',
  'home_debtsLoans',
  'card_instalments',
  'gam3ya_title',
  'main_recurring',
  'analysis_tabMonth',
  'budget_budgets',
  'position_savingsGoals',
  'insights_insights',
  'home_upcomingPayments',
  'home_cardsAvailableCredit',
  'home_netWorthHistory',
  'home_quickLog',
];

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
    testWidgets('no Home tile draws its record key ($lang)', (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(lang);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 3.0;
      // Tall enough that every tile is laid out: a tile below the fold is
      // not evidence either way.
      tester.view.physicalSize = const Size(1170, 3600);

      final app = await seedPublishLedger(homeExtras: true);
      ServiceLocalizations.setLanguageCode(lang);
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      addTearDown(() => ServiceLocalizations.setLanguageCode('en'));

      await tester.pumpWidget(_app(app, lang));
      await settle(tester);

      final drawn = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .toList();
      for (final key in _specKeys) {
        expect(drawn.contains(key), isFalse,
            reason: 'a Home tile drew the record key "$key" instead of its word');
      }
      // And nothing else on the screen is shaped like a record key either:
      // the fifteen keys above are the ones the specs use today, and a new
      // spec with a new key would slip past the loop without this.
      final keyShape = RegExp(r'^[a-z][a-zA-Z]*_[a-zA-Z]+$');
      final keysOnScreen = drawn.where(keyShape.hasMatch).toList();
      expect(keysOnScreen, isEmpty,
          reason: 'these look like record keys drawn as words: $keysOnScreen');
      expect(drawn, isNotEmpty);
    });
  }
}
