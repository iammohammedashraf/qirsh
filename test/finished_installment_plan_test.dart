// Two faults the same plan showed at once.
//
// A plan that had paid its last instalment still kept a row on the recurring
// screen, with Pay, Skip and Pause on it, and it still counted in the
// Installments tab - "Installments (4)" for three live plans. And the list and
// the detail page counted different days to the same date: the list cut both
// ends to dates, the detail page subtracted the raw clock, so at 11:33 pm a
// plan due in 31 days read 30 on its own page.
//
// The clock is pinned with a time of day on purpose: a count that only works
// at midnight is the fault itself.

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/recurring_detail_screen.dart';
import 'package:expensy/screens/recurring_screen.dart';
import 'package:expensy/utils/calendar_days.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/numerals.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

final DateTime _now = DateTime(2027, 1, 1, 23, 33);

RecurringPayment _plan({
  required String id,
  required String name,
  required double amount,
  required DateTime next,
  DateTime? end,
  String type = 'subscription',
  int paid = 0,
}) =>
    RecurringPayment(
      id: id,
      name: name,
      accountId: 'acc_cib',
      categoryId: 'cat_bills',
      amount: amount,
      paymentType: 'expense',
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(2026, 11, 1),
      nextDate: next,
      endDate: end,
      paidPayments: paid,
      recurringType: type,
    );

Future<AppProvider> _seed() async {
  SharedPreferences.setMockInitialValues({});
  AppDatabase.setInstanceForTesting(AppDatabase(NativeDatabase.memory()));
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 24000,
      colorValue: 0xFF2A9D8F));
  app.categories = [
    AppCategory(id: 'cat_bills', name: 'Bills', type: 'expense', colorValue: 0),
  ];
  app.recurring = [
    _plan(
        id: 'r_live1',
        name: 'Music',
        amount: 500,
        next: DateTime(2027, 1, 10),
        end: DateTime(2027, 6, 1),
        type: 'installment',
        paid: 2),
    _plan(
        id: 'r_live2',
        name: 'Insurance',
        amount: 900,
        next: DateTime(2027, 1, 12),
        end: DateTime(2027, 4, 1),
        type: 'installment',
        paid: 1),
    // Three of three paid, term over on 1 January, next date already behind
    // it. This is the plan from the photographs.
    _plan(
        id: 'r_done',
        name: 'Mannol Engine Oil',
        amount: 200.98,
        next: DateTime(2027, 2, 1),
        end: DateTime(2027, 1, 1),
        type: 'installment',
        paid: 3),
  ];
  return app;
}

Widget _wrap(AppProvider app, Widget home) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: home,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a day count is whole days whatever the hour', () {
    final due = DateTime(2027, 2, 1);
    expect(calendarDaysUntil(due, now: DateTime(2027, 1, 1, 0, 1)), 31);
    expect(calendarDaysUntil(due, now: DateTime(2027, 1, 1, 23, 33)), 31);
    expect(calendarDaysUntil(due, now: DateTime(2027, 1, 2, 0, 1)), 30);
    expect(calendarDaysUntil(DateTime(2027, 1, 1, 23, 59), now: _now), 0);
    expect(calendarDaysUntil(DateTime(2026, 12, 30), now: _now), -2);
  });

  test('a spring clock change does not shorten a count', () {
    // Egypt moves the clock forward in April; the days between two dates are
    // the same number of days either way.
    expect(calendarDaysUntil(DateTime(2027, 5, 1), now: DateTime(2027, 4, 1, 9)),
        30);
  });

  testWidgets('a finished instalment plan keeps no row and no count',
      (tester) async {
    await loadTestFonts();
    await withClock(Clock.fixed(_now), () async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = await _seed();
      Numerals.setLanguageCode('en');
      await tester.pumpWidget(_wrap(app, const RecurringScreen()));
      await settle(tester);

      expect(find.text('Mannol Engine Oil'), findsNothing,
          reason: 'a plan that has paid its last instalment is not active');
      expect(find.text('Installments (2)'), findsOneWidget,
          reason: 'two live instalment plans, not three');
      // Open the Installments list itself: the finished plan must not be a
      // row on it either, so it cannot offer Pay, Skip or Pause.
      await tester.tap(find.text('Installments (2)'));
      await settle(tester);
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Mannol Engine Oil'), findsNothing);
      expect(find.text('Pay'), findsWidgets);
    });
  });

  test('the payment itself is refused, not just the row that offered it', () async {
    // Hiding the row leaves every other route open: the confirm-payment sheet,
    // a bulk pay, auto-pay. The write is where the door is closed.
    final app = await _seed();
    final finished = app.recurring.last;
    final before = app.transactions.length;
    await expectLater(
        app.markRecurringPaid(finished), throwsA(isA<FinishedPlanException>()));
    expect(app.transactions.length, before,
        reason: 'nothing posted against a finished plan');
    expect(app.recurring.last.paidPayments, 3,
        reason: 'no fourth instalment was recorded');
  });

  testWidgets('its own page says it is done instead of counting days',
      (tester) async {
    await loadTestFonts();
    await withClock(Clock.fixed(_now), () async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = await _seed();
      Numerals.setLanguageCode('en');
      await tester.pumpWidget(_wrap(
          app,
          RecurringDetailScreen(
              recurring: app.recurring.last,
              fmt: (v) => formatAmount(v, 'EGP'))));
      await settle(tester);

      expect(find.text('ALL INSTALLMENTS COMPLETED'), findsWidgets);
      expect(find.textContaining('DUE IN'), findsNothing);
    });
  });
}
