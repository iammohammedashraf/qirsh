// test/day_header_relative_words_test.dart
// His words (app chat, Dec 28 2026): the ledger's day header gets Today and
// Yesterday back. For those two days the weekday's name is replaced by the
// word - Today/Yesterday in English, «اليوم»/«أمس» in Arabic - and the date
// beside it stays exactly as it is. Every other day keeps its weekday.
import 'dart:convert';

import 'package:clock/clock.dart';

import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/transactions_screen.dart';
import 'package:expensy/theme/ember.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/pinned_day.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  test('the day header says the word it is given, and keeps the date', () {
    final when = DateTime(2026, 12, 28);
    final english = emberDayParts(when, 'en', leadWord: 'Today');
    expect(english.dateLine, 'Today');
    expect(english.year, '26');
    // Without the word it is the weekday and the date, exactly as before.
    expect(emberDayParts(when, 'en').dateLine, 'Monday, 28 Dec');

    // The Arabic header writes the app's own digits, which are the language's:
    // Arabic-Indic while the app is in Arabic.
    ServiceLocalizations.setLanguageCode('ar');
    final arabic = emberDayParts(when, 'ar', leadWord: 'اليوم');
    expect(arabic.dateLine, 'اليوم');
    expect(emberDayParts(when, 'ar').dateLine, 'الاثنين، ٢٨ ديسمبر');
    ServiceLocalizations.setLanguageCode('en');
  });

  pinnedTestWidgets('today and yesterday take the word, every other day the weekday',
      (tester) async {
    final now = DateTime(2026, 12, 28, 15, 0);
    Widget host(DateTime when) => Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: EmberDayLabel(
              when: when,
              localeName: 'en',
              todayWord: 'Today',
              yesterdayWord: 'Yesterday',
              now: now,
            ),
          ),
        );

    await tester.pumpWidget(host(DateTime(2026, 12, 28, 1, 0)));
    expect(find.text('Today'), findsOneWidget);

    await tester.pumpWidget(host(DateTime(2026, 12, 27, 23, 0)));
    expect(find.text('Yesterday'), findsOneWidget);

    await tester.pumpWidget(host(DateTime(2026, 12, 26)));
    expect(find.text('Saturday, 26 Dec'), findsOneWidget);
    expect(find.textContaining('Today'), findsNothing);
  });

  pinnedTestWidgets('the ledger names today and yesterday, and no other day',
      (tester) async {
    await loadTestFonts();
    final app = await seedPublishLedger();
    final anchor = publishLedgerAnchor;
    final cat = app.categories.firstWhere((c) => c.type == 'expense').id;
    for (final daysAgo in [0, 1]) {
      await app.addTransaction(AppTransaction(
        id: 'tx_relative_$daysAgo',
        type: 'expense',
        amount: 120.0 + daysAgo,
        description: 'relative row',
        currency: 'EGP',
        categoryId: cat,
        accountId: 'acc_cib',
        date: anchor.subtract(Duration(days: daysAgo)),
        note: 'relative row',
      ));
    }

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: const RepaintBoundary(
            key: shotKey, child: Scaffold(body: TransactionsScreen())),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final today = emberDayParts(anchor, 'en', leadWord: 'Today').dateLine;
    final yesterday =
        emberDayParts(anchor.subtract(const Duration(days: 1)), 'en',
                leadWord: 'Yesterday')
            .dateLine;
    expect(find.text(today), findsOneWidget);
    expect(find.text(yesterday), findsOneWidget);
    // A day further back keeps its weekday.
    final older = emberDayParts(anchor.subtract(const Duration(days: 2)), 'en')
        .dateLine;
    expect(find.text(older), findsOneWidget);
  });

  for (final lang in ['en', 'ar']) {
    pinnedTestWidgets('the ledger day header, in words ($lang)', (tester) async {
      await loadTestFonts();
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode({'languageCode': lang}),
      });
      final app = await seedPublishLedger();
      final anchor = publishLedgerAnchor;
      final cat = app.categories.firstWhere((c) => c.type == 'expense').id;
      for (final daysAgo in [0, 1]) {
        await app.addTransaction(AppTransaction(
          id: 'tx_relative_$daysAgo',
          type: 'expense',
          amount: 120.0 + daysAgo,
          description: 'relative row',
          currency: 'EGP',
          categoryId: cat,
          accountId: 'acc_cib',
          date: anchor.subtract(Duration(days: daysAgo)),
          note: 'relative row',
        ));
      }

      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(),
          builder: (context, nav) => RepaintBoundary(key: shotKey, child: nav!),
          home: const Scaffold(body: TransactionsScreen()),
        ),
      ));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final word = lang == 'ar' ? 'اليوم' : 'Today';
      final yesterdayWord = lang == 'ar' ? 'أمس' : 'Yesterday';
      final today =
          emberDayParts(anchor, lang, leadWord: word).dateLine;
      expect(find.text(today), findsOneWidget,
          reason: 'the ledger does not name today in $lang');
      final yesterday = emberDayParts(
              anchor.subtract(const Duration(days: 1)), lang,
              leadWord: yesterdayWord)
          .dateLine;
      expect(find.text(yesterday), findsOneWidget,
          reason: 'the ledger does not name yesterday in $lang');

      await captureFrame(tester, 'round8-day-header-$lang',
          onStage: find.text(today));
    });
  }
}
