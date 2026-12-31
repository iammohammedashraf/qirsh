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

/// How many pages the story's page view has travelled, as a fraction: 0.0 is
/// the first slide, 3.0 is the habit slide.
///
/// Read from the app's own scroll position rather than counted from taps. The
/// story advances itself on a five-second timer and the emulator draws far
/// slower than a phone, so a tap count says nothing about which slide is on
/// screen; the position does.
double _slidePosition(WidgetTester tester) {
  final pageView = find.byType(PageView);
  expect(pageView, findsOneWidget, reason: 'the story has no page view');
  // A slide can carry a scrollable of its own, so this takes the page view's
  // own scrollable: the first one it builds.
  final scrollable =
      find.descendant(of: pageView, matching: find.byType(Scrollable)).first;
  final position = tester.state<ScrollableState>(scrollable).position;
  return position.pixels / position.viewportDimension;
}

/// Pumps until the page view has come to rest, so a position read afterwards is
/// the slide it settled on and not a point on the way there.
Future<void> _settle(WidgetTester tester) async {
  final pageView = find.byType(PageView);
  if (pageView.evaluate().isEmpty) return;
  final scrollable =
      find.descendant(of: pageView, matching: find.byType(Scrollable)).first;
  final position = tester.state<ScrollableState>(scrollable).position;
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (position.activity is IdleScrollActivity) break;
  }
}

/// Starts the story again from its first slide, by rebuilding the screen: the
/// story is a stateful widget whose timer starts in initState, so a fresh tree
/// is the same thing a person sees when they open Wrapped.
Future<void> _restartStory(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 50));
  await _settle(tester);
}

/// Taps the half of the story that moves it forward, and says whether the page
/// view actually moved. In Arabic the row of tap zones is laid out right to
/// left, so the side that advances is not the side it is in English; this tries
/// the reading direction's own forward side first and the other one if the page
/// view did not move.
Future<bool> _tapForward(WidgetTester tester, Size size) async {
  final before = _slidePosition(tester);
  for (final x in <double>[0.28, 0.72]) {
    await tester.tapAt(Offset(size.width * x, size.height * 0.6));
    await tester.pump(const Duration(milliseconds: 50));
    await _settle(tester);
    if (_slidePosition(tester) > before + 0.5) return true;
  }
  return false;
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
    final screen = _app(app, 'ar');
    await tester.pumpWidget(screen);
    // The first build is the expensive one on this emulator. Pay it here, then
    // start the story again so the slide hunt below runs on a warm engine and
    // on a story that is definitely at its first slide.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;

    // Walk to the habit slide, reading the page view's own position. Earlier
    // runs photographed the receipt slide because the story had already run to
    // its end behind a fixed pump count; this cannot pass unless the story is
    // actually resting on slide four.
    var arrived = false;
    for (var attempt = 0; attempt < 3 && !arrived; attempt++) {
      await _restartStory(tester, screen);
      for (var tap = 0; tap < 6; tap++) {
        final at = _slidePosition(tester);
        if ((at - 3).abs() < 0.05) {
          arrived = true;
          break;
        }
        if (at > 3.05) break; // ran past it: the receipt is the last slide
        if (!await _tapForward(tester, size)) break;
      }
    }
    expect(arrived, isTrue,
        reason:
            'the story never came to rest on slide four: the page view is at '
            '${_slidePosition(tester).toStringAsFixed(2)} pages');
    // The habit slide's own words, so the frame is of the slide this shot is
    // for and not of a neighbour that happens to sit three pages in.
    expect(find.textContaining('من أصل'), findsOneWidget,
        reason: 'slide four is not the habit slide');

    // Hold a finger down on the story: that pauses it, and a paused story
    // cannot move out from under the screenshot while Android renders it.
    final hold =
        await tester.startGesture(Offset(size.width * 0.5, size.height * 0.55));
    await tester.pump(const Duration(milliseconds: 900));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await binding.takeScreenshot('wrapped-ar-4-device');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await binding.takeScreenshot('wrapped-ar-4-device-b');
    await hold.up();
    await tester.pump();
  });
}
