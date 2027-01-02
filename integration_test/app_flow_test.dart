// Runs the real app on an Android emulator (CI job "Emulator tests").
// Uses a throw-away dataset created here. Nothing personal.
//
// Two conventions this file has to keep. Both were learned the hard way on
// 26 December, and both are about a test that hangs or lies instead of failing.
//
// 1. Never `pumpAndSettle` on a screen that carries VersionIndicator. Its dot
//    repeats forever by design (`_pulse.repeat` in lib/widgets/version_indicator.dart),
//    so the tree never settles: pumpAndSettle waits out its ten-minute timeout
//    and throws. That is exactly how the walk died in 170's run, at boot, on the
//    Home screen. Wait for the widget the next step actually needs, through
//    waitFor() below, which fails by name when it is missing instead of sleeping
//    past it. The dot itself is right; a test that asks a pulsing screen to
//    settle is wrong.
//
// 2. Home is a ListView, and its account rows sit below the net-worth and
//    safe-to-spend cards, so a row can be absent from the tree until it is
//    scrolled into view. revealOnHome() scrolls to it and fails by name when it
//    is not in the list at all, so "below the fold" and "not rendered" stay two
//    different answers.
import 'package:expensy/main.dart' as app;
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/database/db_helper.dart';
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/utils/capture_pairs.dart';
import 'package:expensy/widgets/gam3ya_sheets.dart';
import 'package:expensy/widgets/home/net_worth_card.dart';
import 'package:expensy/widgets/payment_sheets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Pumps until [finder] is in the tree, or fails with the name of the thing
  /// that never came. Never settles the tree: see note 1 at the top of the file.
  /// What the screen is holding, for a probe line: enough text to tell a screen
  /// that has no rows from one that has rows with other names.
  String screenTexts(WidgetTester tester, {int most = 14}) {
    final all = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => (t.data ?? '').replaceAll('\n', ' '))
        .where((d) => d.isNotEmpty)
        .take(most)
        .toList();
    return all.join(' | ');
  }

  Future<void> waitFor(WidgetTester tester, Finder finder, String what,
      {Duration timeout = const Duration(seconds: 40)}) async {
    final deadline = DateTime.now().add(timeout);
    // Counted, and reported when the wait gives up: a wait that does not pump is
    // a forty-second sleep, and a forty-second sleep produces a row that was
    // there, gone, and never back with the app doing nothing wrong. If the count
    // is what forty seconds of 200ms pumps should be, the wait pumped.
    var pumps = 0;
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.pump(const Duration(milliseconds: 200));
      pumps++;
    }
    debugPrint('WAIT "$what" gave up after $pumps pumps; screen holds: '
        '${screenTexts(tester)}');
    fail('$what did not appear within ${timeout.inSeconds}s '
        '($pumps pumps; screen holds: ${screenTexts(tester)})');
  }

  /// Scrolls Home to the end of its list until [finder] is in the tree.
  ///
  /// The list is moved by its own position, not by a drag: a drag has to land
  /// on a hit-testable point, and on the second test of a run the point under
  /// the list's centre belongs to something else, so every drag missed and the
  /// list never moved - which reads exactly like a screen that did not render
  /// the row. jumpTo has no such dependency. A row that is still missing when
  /// the list is at its end is a screen that did not render it, and that is
  /// said out loud rather than left to look like a flick that fell short.
  Future<void> revealOnHome(WidgetTester tester, Finder finder, String what,
      {Future<void> Function()? during}) async {
    // What the reveal found when it was called, for the one line it prints at
    // the end: an entry count taken after the loop is not an entry count.
    final foundAtEntry = finder.evaluate().length;
    // [during] runs once, from inside this helper, after its first step: a test
    // that wants the screen to change while the reveal is running hands the
    // change in rather than pumping beside it. Pumping from the test body while
    // this is in flight is two chains driving one tester, which the framework
    // refuses outright - "Guarded function conflict. You must use await with
    // all Future-returning test APIs" - and that is what this parameter exists
    // to make impossible.
    var ran = false;
    Future<void> runDuring() async {
      if (ran || during == null) return;
      ran = true;
      await during();
    }

    if (finder.evaluate().isNotEmpty) {
      final before = screenTexts(tester);
      await runDuring();
      debugPrint('REVEAL "$what" entry=${foundAtEntry} path=early '
          'afterDuring=${finder.evaluate().length} '
          'before=[$before] after=[${screenTexts(tester)}]');
      return;
    }
    final vertical = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    expect(vertical, findsWidgets,
        reason: 'the home screen has no vertical list to scroll');
    // The list's ScrollPosition is resolved again on every step: Home rebuilds
    // while this runs - a provider notification is enough - and a position held
    // across a rebuild is a disposed position, which is how this threw
    // "A ScrollPositionWithSingleContext was used after being disposed".
    var moved = 0.0;
    for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
      if (vertical.evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 100));
        continue;
      }
      final position = tester.state<ScrollableState>(vertical.first).position;
      if (!position.hasContentDimensions || !position.hasPixels) {
        await tester.pump(const Duration(milliseconds: 100));
        continue;
      }
      if (position.pixels >= position.maxScrollExtent) break;
      final next = position.pixels + 300;
      moved = next > position.maxScrollExtent ? position.maxScrollExtent : next;
      position.jumpTo(moved);
      await tester.pump(const Duration(milliseconds: 150));
      await runDuring();
    }
    if (finder.evaluate().isEmpty) {
      fail('$what is not on the home screen even with its list scrolled to the '
          'end (${moved.round()}px of content scrolled)');
    }
    // What the reveal saw, printed once, at the end.
    //
    // It was two lines first - one before the final move and one after - and a
    // run printed the second without the first, which left a gap that read like
    // evidence. A probe that prints one of its two lines is worse than no probe,
    // so the states are recorded and reported together: one line, one place,
    // nothing to lose between them.
    final foundBefore = finder.evaluate().length;
    // Found is not the same as reachable: a row built at the edge of the viewport
    // is in the tree and still not tappable. One more short move brings it in
    // without leaving the list.
    if (vertical.evaluate().isNotEmpty) {
      final position = tester.state<ScrollableState>(vertical.first).position;
      if (position.hasContentDimensions &&
          position.hasPixels &&
          position.pixels < position.maxScrollExtent) {
        final next = position.pixels + 120;
        position.jumpTo(
            next > position.maxScrollExtent ? position.maxScrollExtent : next);
        await tester.pump(const Duration(milliseconds: 150));
      }
    }
    var pixels = -1.0;
    var max = -1.0;
    if (vertical.evaluate().isNotEmpty) {
      final position = tester.state<ScrollableState>(vertical.first).position;
      if (position.hasPixels) pixels = position.pixels;
      if (position.hasContentDimensions) max = position.maxScrollExtent;
    }
    debugPrint('REVEAL "$what" entry=$foundAtEntry before=$foundBefore '
        'after=${finder.evaluate().length} pixels=$pixels max=$max '
        'lists=${vertical.evaluate().length}');
  }

  // Whether the current surface has been converted for screenshots.
  var converted = false;

  /// Closes the What's New card when this launch shows one.
  ///
  /// This is what every device run since 166 was actually failing on. The card
  /// is opaque and sits on top of Home, so the walk's home assertions were
  /// looking for account rows behind a first-install card and reporting "did
  /// not appear" - which reads exactly like an app that lost the account, and
  /// was never the app. The card's own Done is the control a person uses, so
  /// the walk uses it too: tapping it also proves that control closes the card.
  /// Bounded on both sides - the card must arrive, and it must go - and each
  /// failure names which of the two it was.
  Future<void> dismissWhatsNew(WidgetTester tester) async {
    final done = find.byKey(const Key('whatsNewDone'));
    final arrives = DateTime.now().add(const Duration(seconds: 30));
    while (done.evaluate().isEmpty && DateTime.now().isBefore(arrives)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    if (done.evaluate().isEmpty) {
      debugPrint('WHATS_NEW no card on this launch');
      return;
    }
    await tester.tap(done.first);
    final closes = DateTime.now().add(const Duration(seconds: 30));
    while (done.evaluate().isNotEmpty && DateTime.now().isBefore(closes)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    if (done.evaluate().isNotEmpty) {
      fail('the What\'s New card did not close after tapping its Done, so the '
          'home screen behind it is unreachable');
    }
    debugPrint('WHATS_NEW dismissed with its own Done');
  }

  Future<AppProvider> boot(WidgetTester tester) async {
    // Each test runs on its own surface, and a surface that has been converted
    // for screenshots does not stay converted across tests: the second test's
    // first capture threw "Call convertFlutterSurfaceToImage() before taking a
    // screenshot". The flag follows the surface, so it is reset with it.
    converted = false;
    // A fresh install starts on the language screen, and this test drives the
    // provider rather than the screens, so every capture used to be that one
    // onboarding frame. The app is put in the state a person is in after
    // onboarding - before it starts, not by tapping through it - so the screen
    // under each capture is the screen its name claims.
    final prefs = await SharedPreferences.getInstance();
    // Whether this launch will put the What's New card in front of Home. The
    // card is shown on the launch *after* the one that records the install, so
    // the first test in this file never sees it and every test after it starts
    // behind it. Read before launching, because the launch itself records the
    // install and would turn the answer true for the test that is starting.
    final cardExpected = prefs.getBool('whats_new_installed') == true;
    await prefs.setString('settings',
        jsonEncode({'onboarded': true, 'languageCode': 'en', 'currency': 'EGP'}));
    app.main();
    // A single pumpAndSettle can return before runApp has happened (no frames
    // scheduled yet), so pump until the app widget is actually in the tree.
    final deadline = DateTime.now().add(const Duration(minutes: 2));
    while (find.byType(app.ExpensyApp).evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('ExpensyApp did not appear within 2 minutes of launch');
      }
      await tester.pump(const Duration(milliseconds: 500));
    }
    // The app is up when Home's first card is: that is the screen the walk
    // starts on, and waiting for it is waiting for the thing the next line uses.
    await waitFor(tester, find.byType(NetWorthCard), 'the home screen');
    if (cardExpected) await dismissWhatsNew(tester);
    return Provider.of<AppProvider>(tester.element(find.byType(app.ExpensyApp)),
        listen: false);
  }

  // Every capture's bytes, so the test can hold that the three states are three
  // pictures. Identical files were the whole defect: three names over one frame,
  // and a run that passed because nothing compared them.
  final shots = <String, List<int>>{};
  Future<void> shot(WidgetTester tester, String name) async {
    if (!converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
    }
    // Two frames, not a settle: one to rebuild and one to paint, because a
    // surface read before it has painted hands back the previous frame - which is
    // how 01_launch and 02_home_with_data came back identical. A screen carrying
    // the version dot never settles, so a settle is not an option here either.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final bytes = await binding.takeScreenshot(name);
    shots[name] = bytes;
    expect(bytes, isNotEmpty, reason: '$name came back empty');
  }

  testWidgets('launch, add data, loans, backup round trip', (tester) async {
    final p = await boot(tester);
    await shot(tester, '01_launch');

    await p.addAccount(Account(
        id: 'it_a1', name: 'Test Bank', type: 'bank', balance: 5000,
        colorValue: 0xFF2A9D8F));
    await p.addTransaction(AppTransaction(
        id: 'it_t1', type: 'expense', amount: 250, description: 'Test lunch',
        accountId: 'it_a1', categoryId: 'cw_general_misc',
        date: DateTime.now(), currency: 'EGP'));
    await revealOnHome(tester, find.text('Test Bank'),
        'the account the walk created, on the home screen');
    expect(p.accounts.any((a) => a.id == 'it_a1'), isTrue,
        reason: 'the provider did not take the account the walk added');
    expect(p.accountById('it_a1')!.balance, 4750);
    await shot(tester, '02_home_with_data');

    // Loan: payment above what is left is refused, exact payment settles.
    await p.addLoan(Loan(
        id: 'it_l1', name: 'Test loan', principal: 300, currency: 'EGP',
        startDate: DateTime(2026, 1, 1), endDate: DateTime(2026, 4, 1),
        accountId: 'it_a1'));
    final loan = p.loans.firstWhere((l) => l.id == 'it_l1');
    await expectLater(p.payLoanInstallment(loan, amount: 999),
        throwsA(isA<LoanOverpaymentException>()));
    await p.payLoanInstallment(loan, amount: 300);
    expect(p.loans.firstWhere((l) => l.id == 'it_l1').isSettled, isTrue);
    expect(p.accountById('it_a1')!.balance, 4450);

    // Full backup round trip through the real on-device database.
    final json = await DBHelper.exportAll();
    final before = p.accountById('it_a1')!.balance;
    await p.addTransaction(AppTransaction(
        id: 'it_t2', type: 'expense', amount: 100, description: 'After backup',
        accountId: 'it_a1', categoryId: 'cw_general_misc',
        date: DateTime.now(), currency: 'EGP'));
    expect(p.accountById('it_a1')!.balance, before - 100);
    await p.restoreBackupData(json);
    await revealOnHome(tester, find.text('Test Bank'),
        'the account the restore brought back, on the home screen');
    expect(p.accountById('it_a1')!.balance, before);
    expect(p.transactions.any((t) => t.id == 'it_t2'), isFalse);
    expect(p.transactions.any((t) => t.id == 'it_t1'), isTrue);
    await shot(tester, '03_after_restore');

    // Open the add-transaction screen from the floating button.
    final fab = find.byType(FloatingActionButton);
    if (fab.evaluate().isNotEmpty) {
      await tester.tap(fab.first);
      await waitFor(tester, find.byType(AddTransactionScreen),
          'the add-transaction screen');
      await shot(tester, '04_add_transaction');
      // Back to Home before this test ends. The next test boots the app again in
      // the same process, and a screen left pushed by this one would sit over
      // Home while the next test asserted about Home.
      Navigator.of(tester.element(find.byType(Scaffold).first)).pop();
      await waitFor(tester, find.byType(NetWorthCard),
          'the home screen after closing the add-transaction screen');
    }

    // The assertion that stops this drifting back: a launch, a home screen with
    // data, and a screen after a restore are three different pictures. The
    // comparison is a function so it can be tested both ways without an
    // emulator - see lib/utils/capture_pairs.dart and its test.
    final problems = capturePairProblems(shots, [
      ['01_launch', '02_home_with_data'],
      ['02_home_with_data', '03_after_restore'],
      ['01_launch', '03_after_restore'],
    ]);
    expect(problems, isEmpty, reason: problems.join('\n'));
  });


  // The screens, on the device. The widget tests mount screens directly in a
  // harness with test fonts; this walks the real app the way a person does, so
  // a fault in startup, routing or the provider's load shows up here and
  // nowhere else. The assertions are about content, not pixels: a blank screen
  // has bytes and differs from another blank screen, so "something was drawn"
  // is not evidence that the right screen was drawn.
  // The reveal is the one piece of this file that has broken repeatedly, and
  // always the same way: it held something across a frame while Home rebuilt
  // underneath it. This forces that rebuild mid-reveal - adding an account
  // notifies the provider, which is exactly what disposed the position the
  // earlier helpers were holding - and then holds that the reveal still lands
  // the row. It is the both-ways proof for the helper: it fails against one that
  // keeps its position and passes against one that resolves the list each step.
  testWidgets('the home reveal survives a rebuild while it is running',
      (tester) async {
    final p = await boot(tester);
    await p.addAccount(Account(
        id: 'rebuild_a1', name: 'Rebuild Bank', type: 'bank', balance: 4000,
        colorValue: 0xFF2A9D8F));

    // The rebuild is handed to the helper and happens inside its own run, after
    // its first step. Pumping here instead - which is what this test used to do -
    // drives the tester from two chains at once, and the framework refuses that
    // before the reveal ever gets to prove anything.
    await revealOnHome(tester, find.text('Rebuild Bank'),
        'the account row, while the screen rebuilds underneath it',
        during: () async {
      await p.addAccount(Account(
          id: 'rebuild_a2', name: 'Second Bank', type: 'bank', balance: 2500,
          colorValue: 0xFF2A9D8F));
    });

    // A bounded wait, not an instant check: an instant check fails on a frame,
    // and a frame is exactly what a rebuild takes. This fails only if the row
    // never comes back, and that is the app reading.
    await waitFor(tester, find.text('Rebuild Bank'),
        'the account row, after the screen rebuilt underneath the reveal');
  });

  testWidgets('home and the account page render with their data, both languages',
      (tester) async {
    final p = await boot(tester);
    await p.addAccount(Account(
        id: 'walk_a1', name: 'Walk Bank', type: 'bank', balance: 5000,
        colorValue: 0xFF2A9D8F));
    await p.addTransaction(AppTransaction(
        id: 'walk_t1', type: 'expense', amount: 250, description: 'Walk lunch',
        accountId: 'walk_a1', categoryId: 'cw_general_misc',
        date: DateTime.now(), currency: 'EGP'));
    await revealOnHome(tester, find.text('Walk Bank'),
        'the account the walk created, on the home screen');
    expect(p.accounts.any((a) => a.id == 'walk_a1'), isTrue,
        reason: 'the provider did not take the account the walk added');

    // The same bounded wait: the reveal hands back a row that may be one frame
    // from being drawn, and this is the assertion that used to check instantly.
    await waitFor(tester, find.text('Walk Bank'),
        'the account the walk created, on the home screen, after the reveal');
    await shot(tester, 'walk_home_en');

    // The row itself opens the account page; the keyed card lives on the
    // Accounts tab, which is not the screen this test is walking. The row is
    // found again here rather than held from before the capture: taking the
    // picture can leave the list somewhere the row is no longer built, and a
    // finder kept across that is a finder that can go stale.
    await revealOnHome(tester, find.text('Walk Bank'),
        'the account row, right before tapping it');
    await tester.tap(find.text('Walk Bank').first);
    await waitFor(tester, find.textContaining('Walk lunch'),
        'the account page\'s transaction');
    expect(find.text('Walk Bank'), findsWidgets,
        reason: 'the account page did not render the account name');
    await shot(tester, 'walk_account_en');

    Navigator.of(tester.element(find.byType(Scaffold).first)).pop();
    await waitFor(tester, find.byType(NetWorthCard),
        'the home screen after going back from the account page');

    p.updateSetting('languageCode', 'ar');
    await revealOnHome(tester, find.text('Walk Bank'),
        'the account on the Arabic home screen');
    expect(find.text('Walk Bank'), findsWidgets,
        reason: 'the Arabic home screen did not render the account');
    await shot(tester, 'walk_home_ar');
    expect(shots['walk_home_ar'], isNot(equals(shots['walk_home_en'])),
        reason: 'the Arabic home screen is the English picture: the language '
            'never applied, and a screenshot here would be a lie');
  });

  // The Pay path, on the device, in Arabic: both sheets as a person sees them,
  // then a payment made from one of them through the ledger that is now one.
  //
  // The card is a debit card whose ledger is the bank account, so the proof is
  // not "something was written": it is that the account paid and the card's own
  // figure did not move. That is the defect #388 fixed, and a screenshot cannot
  // show it, so the numbers are read off the provider.
  testWidgets('both sheets in Arabic, and a payment that lands on the account',
      (tester) async {
    final p = await boot(tester);
    p.updateSetting('languageCode', 'ar');
    await p.addAccount(Account(
        id: 'pay_bank',
        name: 'Pay Bank',
        type: 'bank',
        balance: 5000,
        colorValue: 0xFF2A9D8F));
    await p.addAccount(Account(
        id: 'pay_card',
        name: 'Pay Card',
        type: 'debit',
        balance: 0,
        colorValue: 0xFF1E88E5,
        linkedAccountId: 'pay_bank'));
    final circle = Gam3ya(
        id: 'pay_circle',
        name: 'Pay Circle',
        monthlyAmount: 200,
        durationMonths: 10,
        startDate: DateTime.now(),
        accountId: 'pay_card');
    await p.addGam3ya(circle);
    await waitFor(tester, find.byType(NetWorthCard), 'the home screen again');

    final ctx = tester.element(find.byType(NetWorthCard));

    // 1. The confirm-payment sheet, in Arabic, on the card.
    showPaymentConfirmSheet(ctx,
        skip: false,
        summary: 'Pay Circle · 200.00 EGP',
        initial: DateTime.now(),
        choice: PayChoice('pay_card'));
    await waitFor(tester, find.byKey(const Key('payConfirmBtn')),
        'the confirm-payment sheet in Arabic');
    await shot(tester, 'walk_pay_confirm_ar');
    Navigator.of(tester.element(find.byKey(const Key('payConfirmBtn')))).pop();
    await waitFor(tester, find.byType(NetWorthCard),
        'the home screen after closing the confirm sheet');

    // 2. The gam3ya log sheet, in Arabic, and a payment made from it.
    final bankBefore = p.accountById('pay_bank')!.balance;
    final cardBefore = p.accountById('pay_card')!.balance;
    showGam3yaLogSheet(tester.element(find.byType(NetWorthCard)),
        circle: circle, mode: Gam3yaSheetMode.pay, index: 0);
    await waitFor(tester, find.byKey(const Key('gam3yaSave')),
        'the gam3ya log sheet in Arabic');
    await shot(tester, 'walk_gam3ya_ar');
    await tester.tap(find.byKey(const Key('gam3yaSave')));
    // The sheet sits over Home, so Home is in the tree whether the save ran or
    // not: waiting for Home proves nothing. The sheet's own save key leaving is
    // what says the sheet closed, and the sheet only closes after it writes.
    final closesBy = DateTime.now().add(const Duration(seconds: 30));
    while (find.byKey(const Key('gam3yaSave')).evaluate().isNotEmpty &&
        DateTime.now().isBefore(closesBy)) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('gam3yaSave')), findsNothing,
        reason: 'the gam3ya sheet did not close after its save was tapped, so '
            'nothing was written');

    // 3. The ledger: the account paid, the card did not.
    debugPrint('PAY PATH bank=${p.accountById('pay_bank')!.balance} '
        'card=${p.accountById('pay_card')!.balance} '
        'transactions=${p.transactions.length} '
        'records=${p.gam3yaPaymentsFor('pay_circle').length}');
    expect(p.accountById('pay_bank')!.balance, bankBefore - 200,
        reason: 'the payment did not land on the account the card draws on');
    expect(p.accountById('pay_card')!.balance, cardBefore,
        reason: 'the payment moved the card\'s own figure instead of the '
            'account\'s: the card and its account are two ledgers again');
    await shot(tester, 'walk_after_pay_ar');
  });
}
