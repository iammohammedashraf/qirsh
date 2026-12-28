// The Home Budgets tile prints the Budgets card's figure, not a percentage.
//
// The card prints `budgetPacing(...).spendable` - the allowance less what he
// spent less the bills still to be taken out of it (D-025). The tile printed a
// percentage of the allowance, so the same budget answered "how much is left"
// with an amount on one screen and a percentage on another, and the percentage
// promised money the bills had already spoken for.
//
// He ruled on Dec 28: the tile prints the same spendable amount, and the
// percentage stays small beside it.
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
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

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
    testWidgets('the budgets tile prints the card\'s spendable ($tag)',
        (tester) async {
      await loadTestFonts();
      await initializeDateFormatting(tag);
      ServiceLocalizations.setLanguageCode(tag);
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': tag}),
      });
      final app = await seedPublishLedger(homeExtras: true);
      final cur = app.settings.currency;

      final budget = app.budgets.firstWhere((b) => b.id == 'b_food');
      final pace = app.budgetPacing(budget);
      // The seed's internet bill is due in the budget's own category, so the
      // figure that is his to spend is strictly less than the allowance minus
      // the spending: the bills are in it.
      expect(pace.committed, greaterThan(0),
          reason: 'the seed carries a bill still to come out of this budget');
      expect(pace.spendable, lessThan(pace.allowance - pace.spent),
          reason: 'spendable is the allowance less spending less the bills');

      await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(tag),
          theme: testTheme(),
          home: RepaintBoundary(key: shotKey, child: const HomeScreen()),
        ),
      ));
      await settle(tester, steps: 16);

      // The tile is on the page...
      expect(find.text(dashForTest(tag, 'Budgets')), findsOneWidget);

      // ...and its figure is the card's figure, not a percentage of the
      // allowance.
      final figure = formatAmount(pace.spendable, cur);
      expect(find.text(figure), findsWidgets,
          reason: 'the tile prints the pacing\'s spendable amount: $figure');

      // The percentage is still there, small, beside it - inside the tile's
      // own line, not standing alone as the figure.
      final percent = Numerals.percent(pace.spent / pace.allowance * 100);
      expect(find.text(percent), findsNothing,
          reason: 'the percentage is no longer the tile\'s figure');
      expect(
          find.byWidgetPredicate(
              (w) => w is Text && (w.data ?? '').contains(percent)),
          findsWidgets,
          reason: 'the small line carries the percentage');
      // The line names the budget the figure belongs to, whole: a figure cut
      // by the edge reads as a different figure ("450...."), which is what the
      // first cut of this change did.
      final budgetName = app.categoryById(budget.categoryId)!.name;
      expect(
          find.byWidgetPredicate((w) =>
              w is Text &&
              (w.data ?? '').contains(percent) &&
              (w.data ?? '').contains(budgetName)),
          findsOneWidget,
          reason: 'the small line is the percentage and the budget it belongs '
              'to');

      // The tile sits below the fold on a phone; the frame is taken with it
      // on screen, or it proves nothing about the tile.
      await tester.dragUntilVisible(
          find.text(figure).first,
          find.byType(Scrollable).first,
          const Offset(0, -260));
      await settle(tester, steps: 8);
      await captureFrame(tester, 'home-budget-tile-$tag',
          onStage: find.text(figure).first);
    });
  }
}

/// The tile's title in the app's language, read from the same localisations the
/// screen uses.
String dashForTest(String lang, String title) {
  if (lang == 'ar') return title == 'Budgets' ? 'الميزانيات' : title;
  return title;
}
