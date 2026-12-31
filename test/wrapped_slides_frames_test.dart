// The five Wrapped slides, one frame each, in both languages.
//
// The story advances itself every five seconds on a timer, so a test that pumps
// five seconds moves one slide on; that is how each slide gets its own frame
// without reaching into the widget's private page controller.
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
import 'package:expensy/screens/wrapped_screen.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

/// The month a frame is drawn from. `overspent` is a month that spent more
/// than it took in; `noIncome` is a month with spending and no income at all.
/// Slide one has its own words for both, and neither may be a figure dressed
/// up as the other.
Future<AppProvider> _seed(
    {bool overspent = false,
    bool noIncome = false,
    bool flat = false,
    bool noExpense = false}) async {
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
  // Both names, because his categories are bilingual and an Arabic screen
  // that prints "Food" is printing the wrong one of the two.
  await app.addCategory(AppCategory(
      id: 'cat_food',
      name: 'Food',
      nameAr: 'طعام',
      type: 'expense',
      colorValue: 0xFFE65100));
  await app.addCategory(AppCategory(
      id: 'cat_bills',
      name: 'Bills',
      nameAr: 'فواتير',
      type: 'expense',
      colorValue: 0xFFFF7043));

  Future<void> add(String id, double amount, String cat, int day,
      {String type = 'expense'}) async {
    await app.addTransaction(AppTransaction(
      id: id,
      amount: amount,
      type: type,
      categoryId: type == 'income' ? '' : cat,
      accountId: 'acc_cib',
      date: DateTime(2026, 12, day),
      description: '',
      currency: 'EGP',
    ));
  }

  // Through the provider, not straight into the list: a later load() rebuilds
  // the list from the database and a month seeded in memory reads as empty.
  if (overspent) {
    await add('t1', 4000, '', 1, type: 'income');
    await add('t2', 1450, 'cat_bills', 3);
    await add('t3', 3800, 'cat_food', 8);
    await add('t4', 260, 'cat_food', 11);
  } else if (flat) {
    // Five expenses of the same size: the largest is one of five, not a
    // splurge, and slide three has to say so.
    await add('t1', 12000, '', 1, type: 'income');
    await add('t2', 1400, 'cat_bills', 3);
    await add('t3', 1450, 'cat_food', 8);
    await add('t4', 1500, 'cat_food', 11);
    await add('t5', 1600, 'cat_bills', 17);
    await add('t6', 1550, 'cat_food', 22);
  } else if (noExpense) {
    // Income only: nothing went out at all.
    await add('t1', 12000, '', 1, type: 'income');
  } else if (noIncome) {
    await add('t2', 1450, 'cat_bills', 3);
    await add('t3', 3800, 'cat_food', 8);
  } else {
    await add('t1', 12000, '', 1, type: 'income');
    await add('t2', 1450, 'cat_bills', 3);
    await add('t3', 3800, 'cat_food', 8);
    await add('t4', 260, 'cat_food', 11);
    await add('t5', 900, 'cat_bills', 17);
    await add('t6', 180, 'cat_food', 22);
  }
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  return app;
}

Widget _app(AppProvider app, String lang) => RepoRoot(
      app: app,
      lang: lang,
    );

class RepoRoot extends StatelessWidget {
  final AppProvider app;
  final String lang;
  const RepoRoot({super.key, required this.app, required this.lang});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(lang),
            theme: testTheme(surface: TestSurface.dark, amoled: true),
            home: WrappedScreen(initialMonth: DateTime(2026, 12, 1)),
          ),
        ),
      );
}

/// Waits until the story has come to rest on [index], then lets the slide's own
/// entrance animation finish.
///
/// A fixed number of pumps is what produced a frame of a transition: the story
/// advances by animating its page view, and pumping a set count lands wherever
/// that count lands. This pumps until the page view's own scroll position is a
/// whole page at [index] and its activity is idle, which cannot pass if the app
/// never reached that slide, and fails loudly when it does not arrive in time.
Future<void> settleOnSlide(WidgetTester tester, int index) async {
  final pageView = find.byType(PageView);
  expect(pageView, findsOneWidget, reason: 'the story has no page view');
  // A slide can carry a scrollable of its own, so this takes the page view's
  // own scrollable: the first one it builds.
  final scrollable = find.descendant(of: pageView, matching: find.byType(Scrollable)).first;
  final position = tester.state<ScrollableState>(scrollable).position;
  final target = position.viewportDimension * index;
  var arrived = false;
  for (var i = 0; i < 150; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if ((position.pixels - target).abs() < 0.5 && position.activity is IdleScrollActivity) {
      arrived = true;
      break;
    }
  }
  expect(arrived, isTrue,
      reason: 'the story never settled on slide ${index + 1}: the page view rests at '
          '${position.pixels.toStringAsFixed(1)} where ${target.toStringAsFixed(1)} is that slide');
  // The slide's own entrance animation, at rest.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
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
    testWidgets('The five slides ($lang)', (tester) async {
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

      await tester.pumpWidget(_app(app, lang));
      await settle(tester);

      // Advance by the story's own tap, not by pumping its five-second timer:
      // a pumped clock lands between the timer and the page animation and
      // draws the same slide twice. The tap is what a reader does, it resets
      // the timer each time, and every frame is then a slide the app really
      // shows.
      // The next zone is the wide side of the screen, which is the right in
      // English and the left in Arabic. Pumping only the page animation keeps
      // the five-second timer from advancing a slide on its own, so each frame
      // is the slide its name says.
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      final nextX = lang == 'ar' ? size.width * 0.2 : size.width * 0.8;
      await settleOnSlide(tester, 0);
      for (var i = 1; i <= 5; i++) {
        // The frame is the slide its name says only once the story has come to
        // rest on it; a fixed pump count photographed a transition instead.
        await settleOnSlide(tester, i - 1);
        await captureFrame(tester, 'wrapped-$lang-$i');
        if (i == 5) break;
        await tester.tapAt(Offset(nextX, size.height * 0.5));
        await settle(tester, steps: 5);
      }
    });
  }
  // Slide one's other two readings: a month that spent more than came in, and
  // a month with no income to take a rate from. Both are drawn in both
  // languages because the sentence is longest in Arabic.
  for (final lang in ['en', 'ar']) {
    for (final state in ['overspent', 'noincome']) {
      testWidgets('Slide one, $state ($lang)', (tester) async {
        await loadTestFonts();
        await initializeDateFormatting(lang);
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'settings': jsonEncode({'languageCode': lang}),
        });
        final app = await _seed(
            overspent: state == 'overspent', noIncome: state == 'noincome');
        ServiceLocalizations.setLanguageCode(lang);
        Numerals.setStyle(null);
        Numerals.setLanguageCode(lang);
        addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
        addTearDown(() => Numerals.setLanguageCode('en'));

        await tester.pumpWidget(_app(app, lang));
        await settle(tester);
        await captureFrame(tester, 'wrapped-$lang-1-$state');
      });
    }
  }
  // Slide three's three readings: an expense over twice the month's average, a
  // month of similar expenses with nothing over the line, and a month with no
  // expenses at all.
  for (final lang in ['en', 'ar']) {
    // The splurge month is the one the five-slide run already draws, so it is
    // not drawn twice here; the capture helper refuses two identical frames in
    // one run, and it is right to.
    for (final state in ['flat', 'noexpense']) {
      testWidgets('Slide three, $state ($lang)', (tester) async {
        await loadTestFonts();
        await initializeDateFormatting(lang);
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'settings': jsonEncode({'languageCode': lang}),
        });
        final app = await _seed(
            flat: state == 'flat', noExpense: state == 'noexpense');
        ServiceLocalizations.setLanguageCode(lang);
        Numerals.setStyle(null);
        Numerals.setLanguageCode(lang);
        addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
        addTearDown(() => Numerals.setLanguageCode('en'));

        await tester.pumpWidget(_app(app, lang));
        await settle(tester);
        final size = tester.view.physicalSize / tester.view.devicePixelRatio;
        final nextX = lang == 'ar' ? size.width * 0.2 : size.width * 0.8;
        for (var i = 0; i < 2; i++) {
          await tester.tapAt(Offset(nextX, size.height * 0.5));
          await settle(tester, steps: 5);
        }
        await captureFrame(tester, 'wrapped-$lang-3-$state');
      });
    }
  }
}
