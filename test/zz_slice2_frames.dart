// Frames for Home l10n slice 2: the dashboard off its substitution table.
// Not committed - it exists to prove the screen reads right in both languages,
// which a diff cannot show.
import 'package:drift/native.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/widgets/home/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppProvider app;
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    await loadTestFonts();
    app = await seedPublishLedger(homeExtras: true);
    app.settings.homeLayout = const [
      'budgets:m',
      'spent:m',
      'cards:m',
      'upcoming:m',
      'goals:m',
    ];
  });

  tearDown(() async {
    app.dispose();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Widget harness(Widget child, Locale locale) => RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: testTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        ),
      );

  testWidgets('slice 2 tiles and size chips, both languages', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    for (final locale in const [Locale('en'), Locale('ar')]) {
      useFrameLocale(locale.languageCode);
      final tag = locale.languageCode;

      await tester.pumpWidget(
          harness(const HomeDashboard(editing: false), locale));
      await settle(tester, steps: 16);
      await captureFrame(tester, 'slice2-$tag');

      // The word the table never carried: the budgets tile's committed line
      // used to read "due" in English on an Arabic screen.
      if (tag == 'ar') {
        expect(find.textContaining('مستحق'), findsWidgets,
            reason: 'the committed line is Arabic, not "due"');
        expect(find.textContaining('due'), findsNothing,
            reason: 'no English left on the Arabic dashboard');
      }

      // The analysis tile, whose three lines were English on an Arabic screen
      // because the table matched them as substrings and this slice's first
      // cut dropped the entries that did it.
      app.settings.homeLayout = const ['monthSpend:l'];
      await tester.pumpWidget(
          harness(const HomeDashboard(editing: false), locale));
      await settle(tester, steps: 16);
      await captureFrame(tester, 'slice2-analysis-$tag');
      app.settings.homeLayout = const [
        'budgets:m',
        'spent:m',
        'cards:m',
        'upcoming:m',
        'goals:m',
      ];

      // The budgets tile at full width, where its committed line is drawn.
      app.settings.homeLayout = const ['budgets:l'];
      await tester.pumpWidget(
          harness(const HomeDashboard(editing: false), locale));
      await settle(tester, steps: 16);
      await captureFrame(tester, 'slice2-budget-$tag');
      app.settings.homeLayout = const [
        'budgets:m',
        'spent:m',
        'cards:m',
        'upcoming:m',
        'goals:m',
      ];

      // The size chips, which were English literals until this slice.
      await tester.pumpWidget(
          harness(const HomeDashboard(editing: true), locale));
      await settle(tester, steps: 16);
      await captureFrame(tester, 'slice2-chips-$tag');
      expect(find.text(tag == 'ar' ? 'متوسط' : 'Medium'), findsWidgets);
    }
    clearFrameLocale();
  });
}
