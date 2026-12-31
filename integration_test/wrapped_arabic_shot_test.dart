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
import 'package:flutter/rendering.dart' show RenderParagraph;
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

/// What the habit card's big count actually laid out, read from the paragraph
/// the app built rather than from a picture of it.
///
/// A photograph answers "does it look right to me"; this answers the question
/// underneath it, which is whether the app laid out real glyphs for the digits
/// or a fallback mark. Two readings: the width the paragraph took, and the
/// glyph boxes it produced for each character. The same string at 13 points is
/// the control - that size is drawn elsewhere on the device and reads
/// correctly - so a count that has collapsed to a sliver shows up as a ratio
/// that cannot happen.
void _reportHabitCount(WidgetTester tester) {
  final countText = tester.widgetList<Text>(find.byType(Text)).firstWhere(
        (t) =>
            t.style?.fontSize == 48 && t.style?.fontWeight == FontWeight.w900,
        orElse: () =>
            throw StateError('the habit slide carries no 48-point count'),
      );
  final paragraph =
      tester.renderObject<RenderParagraph>(find.byWidget(countText));
  final text = countText.data!;
  final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length));
  final boxWidth = boxes.fold<double>(0, (w, b) => w + b.toRect().width);

  // The style the paragraph actually resolved to, not the widget's own: the
  // family comes from the theme, and the control has to resolve it the same way
  // or the two widths are not the same string in the same face.
  final style = paragraph.text.style!;
  final small = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontSize: 13)),
    textDirection: TextDirection.rtl,
  )..layout();
  final ascii = TextPainter(
    text: TextSpan(text: '26', style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  final ratio = small.width == 0 ? 0.0 : paragraph.size.width / small.width;
  debugPrint('COUNT: text="$text" '
      'paragraph=${paragraph.size.width.toStringAsFixed(2)}x'
      '${paragraph.size.height.toStringAsFixed(2)} '
      'glyph_boxes=${boxes.length} box_width=${boxWidth.toStringAsFixed(2)} '
      'at13=${small.width.toStringAsFixed(2)} ratio=${ratio.toStringAsFixed(2)} '
      'ascii26=${ascii.width.toStringAsFixed(2)} '
      'family=${paragraph.text.style?.fontFamily} '
      'fallback=${paragraph.text.style?.fontFamilyFallback}');

  // Real digits at 48 points are between three and five times their own width
  // at 13 points. A collapsed or missing glyph is a sliver and lands nowhere
  // near that.
  expect(ratio, greaterThan(2.5),
      reason:
          'the count laid out at ${paragraph.size.width.toStringAsFixed(2)} '
          'where the same digits at 13 points take ${small.width.toStringAsFixed(2)}: '
          'the 48-point count is drawing a mark, not digits');
  expect(ratio, lessThan(5.5),
      reason:
          'the 48-point count laid out far wider than the same digits at 13 '
          'points, so it is not the same string being drawn');
  // The paragraph produced glyph boxes, and they account for the width it took:
  // a fallback mark leaves a box too, but not one this wide.
  expect(boxes, isNotEmpty, reason: 'the count produced no glyph boxes at all');
  expect(boxWidth, greaterThan(paragraph.size.width * 0.8),
      reason:
          'the glyph boxes cover only ${boxWidth.toStringAsFixed(2)} of the '
          '${paragraph.size.width.toStringAsFixed(2)} the paragraph took');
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
    // The first build is the expensive one on this emulator; pay it here so the
    // wait below is spent watching the story rather than waiting for it to
    // appear.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;

    // Stop the story first, then move it with a second finger while the first
    // one holds it still.
    //
    // Waiting for slide four to arrive does not work here: the story advances
    // itself every five seconds, the page view's position is only refreshed
    // when a frame is drawn, and this emulator draws far slower than a phone -
    // two runs in a row found the page view already at 4.00 pages with the
    // story over. A finger held on the story pauses it, and a tap from a second
    // finger still reaches the tap zone, so the slide is placed rather than
    // awaited.
    final pageView = tester.widget<PageView>(find.byType(PageView));
    final controller = pageView.controller!;
    final hold = await tester.startGesture(
      Offset(size.width * 0.5, size.height * 0.55),
      pointer: 1,
    );
    await tester.pump(const Duration(milliseconds: 700)); // long press: paused

    var placed = false;
    for (var step = 0; step < 4 && !placed; step++) {
      final before = controller.page ?? 0;
      await tester.tapAt(Offset(size.width * 0.28, size.height * 0.6),
          pointer: 2);
      await tester.pump(const Duration(milliseconds: 350));
      final after = controller.page ?? 0;
      debugPrint('STORY: tap $step page $before -> $after');
      if ((after - 3).abs() < 0.05) {
        placed = true;
      } else if (after <= before + 0.5) {
        // The second finger did not reach the story. Place the page view
        // directly rather than spend another run on it; the count is drawn by
        // the same widget either way, though the progress bar at the top will
        // then be showing the slide the story itself thinks it is on.
        debugPrint('STORY: the tap did not move the story; placing slide four');
        controller.jumpToPage(3);
        await tester.pump(const Duration(milliseconds: 100));
        placed = true;
      }
    }
    expect(placed, isTrue,
        reason: 'the story could not be placed on slide four: the page view is '
            'at ${_slidePosition(tester).toStringAsFixed(2)} pages');
    // The habit slide's own words, so the frame is of the slide this shot is
    // for and not of a neighbour that happens to sit three pages in.
    expect(find.textContaining('من أصل'), findsOneWidget,
        reason: 'slide four is not the habit slide');
    _reportHabitCount(tester);

    // The finger that has been holding the story still is still down, so the
    // slide cannot move out from under the screenshot while Android renders it.
    await tester.pump(const Duration(milliseconds: 200));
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
