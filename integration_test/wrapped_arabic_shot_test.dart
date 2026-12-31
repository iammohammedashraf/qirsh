// Wrapped slide four, in Arabic, drawn by the device rather than by the test
// faces the frames harness loads.
//
// The frames harness draws with bundled faces it loads itself, and on
// 31 December its Arabic slide-four frame showed the count as a broken mark
// while English showed its number. The one difference that matters is which
// face draws the glyphs, so this asks a real Android device the same question:
// the same widget tree, the same seeded month, the device's own font stack.
//
// Run by tool/emulator_checks.sh when the job is dispatched with wrapped_shot.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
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

import 'package:expensy/theme/app_theme.dart';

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
            theme: buildTheme(
              seed: app.settings.themeSeed,
              dark: true,
              amoled: app.settings.amoledSurfaces,
              appFont: app.settings.appFont,
            ),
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

const Key shotKey = Key('shot');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppDatabase.setInstanceForTesting(AppDatabase(NativeDatabase.memory()));
  });

  testWidgets('the Arabic habit slide, on the device', (tester) async {
    // Android will not hand a screenshot back until the Flutter surface is
    // converted to an image; without this the call throws
    // "Bad state: Call convertFlutterSurfaceToImage() before taking a
    // screenshot" and no frame is saved.
    await binding.convertFlutterSurfaceToImage();
    await initializeDateFormatting('ar');
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': 'ar'}),
    });
    final app = await _seed();
    ServiceLocalizations.setLanguageCode('ar');
    Numerals.setStyle(null);
    Numerals.setLanguageCode('ar');
    await tester.pumpWidget(_app(app, 'ar'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Advance to the habit slide the way a reader does, on the wide side, and
    // stop when that slide is on screen rather than counting taps: the story
    // advances itself every five seconds, so a fixed number of taps landed on
    // the receipt instead. The line under the count is that slide's own words
    // and no other slide carries them.
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final habitLine = find.textContaining('من أصل');
    for (var attempt = 0; attempt < 6; attempt++) {
      if (habitLine.evaluate().isNotEmpty) break;
      await tester.tapAt(Offset(size.width * 0.2, size.height * 0.5));
      for (var j = 0; j < 25; j++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    expect(habitLine, findsOneWidget,
        reason: 'the habit slide never came on screen; the shot would be of another slide');
    for (var j = 0; j < 15; j++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await binding.takeScreenshot('wrapped-ar-4-device');
  });
}
