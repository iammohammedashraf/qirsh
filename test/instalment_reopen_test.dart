// What happens to an instalment when its payment is deleted.
//
// He deleted the last payment of a plan and the instalment never came back to
// what is due: the transaction went, the plan kept the cycle recorded as paid,
// and a plan with nothing left is filtered out of every list. These tests hold
// the three pieces of the fix: the deletion puts the cycle back, a plan that
// was already broken is put back at start-up, and an instalment that fell due
// in an earlier month is still shown, as overdue, with its own date.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/database/db_helper.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/l10n/app_localizations_ar.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/card_instalments_screen.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/widgets/card_instalments_section.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

Future<AppProvider> _seed({String lang = 'en'}) async {
  SharedPreferences.setMockInitialValues({
    'settings': jsonEncode({'languageCode': lang}),
  });
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  await app.addAccount(Account(
      id: 'acc_card',
      name: 'CIB Card',
      type: 'credit',
      balance: -9000,
      currency: 'EGP',
      colorValue: 0xFF8E24AA,
      creditLimit: 60000));
  await app.addCategory(AppCategory(
      id: 'cat_tech',
      name: 'Electronics',
      type: 'expense',
      colorValue: 0xFF1976D2));
  return app;
}

Widget _app(AppProvider app, Widget child, {String lang = 'en'}) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        home: RepaintBoundary(key: shotKey, child: child),
      ),
    );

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

  test('deleting the last payment puts the instalment back', () async {
    final app = await _seed();
    final now = DateTime.now();
    // Six payments, the last one falling due this month on the fifth.
    await app.addRecurring(RecurringPayment(
      id: 'plan_phone',
      name: 'iPhone 17',
      accountId: 'acc_card',
      categoryId: 'cat_tech',
      amount: 1000,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(now.year, now.month - 5, 5),
      nextDate: DateTime(now.year, now.month - 5, 5),
      endDate: DateTime(now.year, now.month, 5),
      recurringType: 'installment',
    ));
    await app.load();

    for (var i = 0; i < 6; i++) {
      final plan = app.recurring.firstWhere((r) => r.id == 'plan_phone');
      await app.markRecurringPaid(plan);
    }
    var plan = app.recurring.firstWhere((r) => r.id == 'plan_phone');
    expect(plan.isInstallmentEnded, isTrue,
        reason: 'six of six paid is a finished plan');

    // The payment he deletes from the transactions list: the last one.
    final lastPayment = app.transactions
        .where((t) => t.recurringId == 'plan_phone')
        .reduce((a, b) => a.date.isAfter(b.date) ? a : b);
    await app.deleteTransaction(lastPayment.id);

    plan = app.recurring.firstWhere((r) => r.id == 'plan_phone');
    expect(plan.isInstallmentEnded, isFalse,
        reason: 'the plan is not finished while one payment is missing');
    expect(plan.remainingPayments, 1);
    expect(DateTime(plan.nextDate.year, plan.nextDate.month, plan.nextDate.day),
        DateTime(now.year, now.month, 5),
        reason: 'the instalment comes back on the day it fell due');
    final history = await app.getHistoryFor('plan_phone');
    expect(history.length, 5,
        reason: 'the deleted payment no longer counts as a paid cycle');
  });

  test('a plan that was already broken is reopened, and says so', () async {
    final app = await _seed();
    final now = DateTime.now();
    for (final id in ['plan_broken', 'plan_sound']) {
      await app.addRecurring(RecurringPayment(
        id: id,
        name: id,
        accountId: 'acc_card',
        categoryId: 'cat_tech',
        amount: 500,
        freqVal: 1,
        freqUnit: 'months',
        startDate: DateTime(now.year, now.month - 2, 5),
        nextDate: DateTime(now.year, now.month - 2, 5),
        endDate: DateTime(now.year, now.month + 1, 5),
        recurringType: 'installment',
      ));
    }
    await app.load();
    for (var i = 0; i < 2; i++) {
      await app.markRecurringPaid(
          app.recurring.firstWhere((r) => r.id == 'plan_broken'));
      await app.markRecurringPaid(
          app.recurring.firstWhere((r) => r.id == 'plan_sound'));
    }
    // The old build's damage: the payment row is gone from the database, and
    // the plan still counts the cycle as paid.
    final brokenPayment = app.transactions
        .firstWhere((t) => t.recurringId == 'plan_broken');
    await DBHelper.deleteTransaction(brokenPayment.id);

    await app.load();
    await app.repairWronglyClosedInstalments();

    final broken = app.recurring.firstWhere((r) => r.id == 'plan_broken');
    expect(broken.paidPayments, 1,
        reason: 'one of its two paid cycles has no payment behind it');
    expect(broken.notes, contains('أُعيد فتح الخطة'),
        reason: 'the plan carries a record of what came back');
    final sound = app.recurring.firstWhere((r) => r.id == 'plan_sound');
    expect(sound.paidPayments, 2,
        reason: 'a plan whose history agrees with its payments is untouched');
    expect(sound.notes, isEmpty);
  });

  test('an instalment that fell due earlier is due now, on its own date',
      () async {
    final now = DateTime.now();
    final plan = RecurringPayment(
      id: 'p',
      name: 'Sofa',
      accountId: 'acc_card',
      categoryId: 'cat_tech',
      amount: 700,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(now.year, now.month - 3, 5),
      nextDate: DateTime(now.year, now.month - 1, 5),
      endDate: DateTime(now.year, now.month + 3, 5),
      paidPayments: 2,
      recurringType: 'installment',
    );
    final overdue = overdueInstalment(plan, now);
    expect(overdue, isNotNull);
    expect(overdue!.month, DateTime(now.year, now.month - 1, 5).month,
        reason: 'it keeps the month it actually fell due in');
    expect(planDatesInMonth(plan, DateTime(now.year, now.month), now: now),
        contains(overdue),
        reason: 'the month he is living in carries it, rather than hiding it');
  });

  testWidgets('the overdue instalment and the finished plan are both on screen',
      (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _seed(lang: 'ar');
    final now = DateTime.now();
    // One plan overdue by a month, one that is finished.
    await app.addRecurring(RecurringPayment(
      id: 'plan_late',
      name: 'Late plan',
      accountId: 'acc_card',
      categoryId: 'cat_tech',
      amount: 700,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(now.year, now.month - 3, 5),
      nextDate: DateTime(now.year, now.month - 1, 5),
      endDate: DateTime(now.year, now.month + 2, 5),
      paidPayments: 2,
      recurringType: 'installment',
    ));
    await app.addRecurring(RecurringPayment(
      id: 'plan_done',
      name: 'Done plan',
      accountId: 'acc_card',
      categoryId: 'cat_tech',
      amount: 400,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(now.year, now.month - 3, 20),
      nextDate: DateTime(now.year, now.month - 1, 20),
      endDate: DateTime(now.year, now.month - 1, 20),
      paidPayments: 3,
      recurringType: 'installment',
    ));
    await app.load();

    await tester.pumpWidget(_app(app, const CardInstalmentsScreen(), lang: 'ar'));
    await settle(tester);

    final l10n = AppLocalizationsAr();
    expect(find.text('Late plan'), findsOneWidget);
    expect(
        find.text(l10n.card_instalmentOverdue(
            AppDate('d MMM').format(DateTime(now.year, now.month - 1, 5)))),
        findsOneWidget,
        reason: 'the overdue instalment names the day it fell due');
    expect(find.byKey(const Key('instFinished')), findsOneWidget);
    expect(find.text('Done plan'), findsOneWidget,
        reason: 'a finished plan has a place he can reach');

    await captureFrame(tester, 'instalments-3-overdue-finished-ar');
  });
}
