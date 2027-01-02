// The calendar card: a day's colour, and a grid that can leave this month.
//
// Two things are pinned here, both from his own words. "Calendar days carry
// colour" - so a day that spent money is tinted by what it spent, from the same
// figure the day sheet prints, and not only days that happen to have something
// due. And a calendar answers questions about months, so the arrows move it:
// the grid is drawn for the month he is looking at, with that month's dots.
//
// The frames are the other half of the proof: the tint has to be visible, and
// it has to be visible in Arabic as well as English.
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
import 'package:expensy/providers/forecast.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:expensy/widgets/position/month_grid.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

/// The fill a day's cell is drawn with. The cell is the first Container inside
/// the keyed cell, and its colour is what a frame would show.
double _fillAlpha(WidgetTester tester, DateTime date) {
  final key = ValueKey('posDayFill-${date.year}-${date.month}-${date.day}');
  final container = tester.widget<Container>(find.byKey(key));
  final deco = container.decoration as BoxDecoration?;
  return deco?.color?.a ?? 0;
}

String _monthName(String lang, DateTime month) => Numerals.digits(
    AppDate('MMMM', lang).format(DateTime(month.year, month.month, 1)));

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

  for (final tag in const ['en', 'ar']) {
    testWidgets('a day carries what it spent, and the grid moves ($tag)',
        (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(tag);
      ServiceLocalizations.setLanguageCode(tag);
      tester.view.physicalSize = const Size(1170, 2100);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': tag}),
      });
      final app = await seedPublishLedger(homeExtras: false);
      final cur = app.settings.currency;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      // A heavy day early in the month and a light one today: the two cells
      // have to differ, or the colour is not carrying an amount at all. The
      // heavy day is never today - a fixed 2nd made the two readings the same
      // cell on the 2nd of any month, and the comparison below compared a
      // pixel with itself.
      final heavy = DateTime(now.year, now.month, today.day == 1 ? 2 : 1, 12);
      final light = today.add(const Duration(hours: 10));

      await app.addTransaction(AppTransaction(
        id: 'tx_heavy',
        type: 'expense',
        amount: 1000,
        description: 'Rent',
        accountId: 'acc_cib',
        categoryId: 'cat_food',
        date: heavy,
      ));
      await app.addTransaction(AppTransaction(
        id: 'tx_light',
        type: 'expense',
        amount: 100,
        description: 'Coffee',
        accountId: 'acc_cib',
        categoryId: 'cat_food',
        date: light,
      ));

      final locale = Locale(tag);
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          theme: testTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: PositionMonthGrid(
                due: const <ForecastItem>[],
                currency: cur,
              ),
            ),
          ),
        ),
      )));
      await settle(tester, steps: 14);

      // The month he is in, named in his language.
      expect(find.text(_monthName(tag, now)), findsOneWidget);

      // A day that spent money carries its colour; the heavier day carries
      // more of it; a day that spent nothing carries none.
      final heavyAlpha = _fillAlpha(tester, heavy);
      final lightAlpha = _fillAlpha(tester, today);
      final emptyAlpha = _fillAlpha(tester, DateTime(now.year, now.month, 15));
      expect(heavyAlpha, greaterThan(0),
          reason: 'the day 1,000 was spent on is tinted');
      expect(lightAlpha, greaterThan(0),
          reason: 'the day 100 was spent on is tinted, and nothing is due on '
              'it: the tint is what a day spent, not what a day owes');
      expect(heavyAlpha, greaterThan(lightAlpha),
          reason: '1,000 on a day reads stronger than 100 on a day');
      if (!heavy.isAtSameMomentAs(today)) {
        expect(emptyAlpha, 0,
            reason: 'a day that spent nothing carries no colour');
      }

      // The month's own figure is beside its name.
      expect(find.byKey(const ValueKey('posMonthSpend')), findsOneWidget);

      await captureFrame(tester, 'calendar-grid-$tag',
          onStage: find.text(_monthName(tag, now)));

      // The arrows leave this month and come back.
      await tester.tap(find.byKey(const ValueKey('posMonthPrev')));
      await settle(tester, steps: 6);
      expect(find.text(_monthName(tag, DateTime(now.year, now.month - 1, 1))),
          findsOneWidget,
          reason: 'the left arrow draws the month before this one');
      expect(_fillAlpha(tester, DateTime(now.year, now.month - 1, 2)), 0,
          reason: 'last month spent nothing in this seed, so it is not tinted');

      await tester.tap(find.byKey(const ValueKey('posMonthNext')));
      await settle(tester, steps: 6);
      await tester.tap(find.byKey(const ValueKey('posMonthNext')));
      await settle(tester, steps: 6);
      expect(find.text(_monthName(tag, DateTime(now.year, now.month + 1, 1))),
          findsOneWidget,
          reason: 'the right arrow draws the month after this one');

      // And a day still opens its sheet from another month.
      await tester.tap(find.byKey(const ValueKey('posMonthPrev')));
      await settle(tester, steps: 6);
      final l10n = await AppLocalizations.delegate.load(locale);
      await tester.tap(find.byKey(
          ValueKey('posDay-${now.year}-${now.month}-${today.day}')));
      await settle(tester, steps: 10);
      expect(find.text(l10n.position_spent), findsOneWidget,
          reason: 'the day sheet opens on the day that was tapped');
      expect(find.text(formatAmount(100, cur)), findsWidgets,
          reason: 'and lists what that day spent');

      await captureFrame(tester, 'calendar-day-$tag',
          onStage: find.text(l10n.position_spent));
    });
  }
}
