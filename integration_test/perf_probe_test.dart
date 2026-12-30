// A speed probe, not a gate. It walks the screens a person lives in and asks
// the framework for the frame timings of each one, in profile mode, on the
// emulator. It asserts almost nothing on purpose: a probe that fails on a slow
// frame reports one number and stops, and the number it needs is the one on the
// screen after it.
//
// Run it through test_driver/perf_driver.dart, which prints the summary of
// every report key:
//
//   flutter drive --driver=test_driver/perf_driver.dart \
//     --target=integration_test/perf_probe_test.dart -d emulator-5554 --profile
//
// The walk follows app_flow_test.dart's two rules: never `pumpAndSettle` on a
// screen carrying VersionIndicator (its dot repeats forever by design), and
// wait for the widget the next step uses rather than for a fixed sleep.

import 'dart:convert';

import 'package:expensy/main.dart' as app;
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/widgets/home/net_worth_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  String screenTexts(WidgetTester tester, {int most = 10}) => tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => (t.data ?? '').replaceAll('\n', ' '))
      .where((d) => d.isNotEmpty)
      .take(most)
      .join(' | ');

  Future<bool> waitFor(WidgetTester tester, Finder finder,
      {Duration timeout = const Duration(seconds: 30)}) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isNotEmpty) return true;
      await tester.pump(const Duration(milliseconds: 100));
    }
    debugPrint('PROBE skipped: nothing matched $finder; screen holds: '
        '${screenTexts(tester)}');
    return false;
  }

  /// Pumps [frames] frames of 16ms, which is what a person's finger produces
  /// while the screen is being looked at. Not a settle: the version dot never
  /// settles.
  Future<void> frames(WidgetTester tester, [int count = 30]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Moves the first vertical list on screen by [moves] steps of 300px and
  /// pumps a frame after each, which is a scroll as far as the engine is
  /// concerned: the same builds, the same paints.
  Future<int> scrollFirstList(WidgetTester tester, {int moves = 8}) async {
    final vertical = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    var moved = 0;
    for (var i = 0; i < moves; i++) {
      if (vertical.evaluate().isEmpty) break;
      final state = tester.state<ScrollableState>(vertical.first);
      final position = state.position;
      if (!position.hasContentDimensions || !position.hasPixels) {
        await tester.pump(const Duration(milliseconds: 16));
        continue;
      }
      final next = position.pixels + 300;
      position.jumpTo(
          next > position.maxScrollExtent ? position.maxScrollExtent : next);
      await tester.pump(const Duration(milliseconds: 16));
      moved++;
    }
    return moved;
  }

  Future<AppProvider> boot(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('settings',
        jsonEncode({'onboarded': true, 'languageCode': 'en', 'currency': 'EGP'}));
    app.main();
    final deadline = DateTime.now().add(const Duration(minutes: 2));
    while (find.byType(app.ExpensyApp).evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        fail('ExpensyApp did not appear within 2 minutes of launch');
      }
      await tester.pump(const Duration(milliseconds: 500));
    }
    await waitFor(tester, find.byType(NetWorthCard),
        timeout: const Duration(minutes: 2));
    // The What's New card sits over Home on a launch after the one that
    // recorded the install, and every screen behind it is unreachable.
    final done = find.byKey(const Key('whatsNewDone'));
    if (done.evaluate().isNotEmpty) {
      await tester.tap(done.first);
      await frames(tester, 10);
    }
    return Provider.of<AppProvider>(tester.element(find.byType(app.ExpensyApp)),
        listen: false);
  }

  /// Seeds enough of a life that every list has rows: three accounts, a card
  /// with a limit, and a month of transactions across categories.
  Future<void> seed(AppProvider p) async {
    await p.addAccount(Account(
        id: 'pf_bank',
        name: 'CIB',
        type: 'bank',
        balance: 26400,
        colorValue: 0xFF1E88E5));
    await p.addAccount(Account(
        id: 'pf_cash',
        name: 'Cash',
        type: 'cash',
        balance: 1850,
        colorValue: 0xFF2A9D8F));
    await p.addAccount(Account(
        id: 'pf_card',
        name: 'CIB Credit',
        type: 'credit',
        balance: -7420.5,
        currency: 'EGP',
        colorValue: 0xFF8E24AA,
        cardHolderName: 'MOHAMED ASHRAF',
        cardNumberLast4: '4821',
        cardExpiry: '09/29',
        statementDay: 25,
        dueDay: 10,
        creditLimit: 60000));
    final cats = p.categories.map((c) => c.id).toList();
    final now = DateTime.now();
    for (var i = 0; i < 60; i++) {
      final cat = cats.isEmpty ? 'cw_general_misc' : cats[i % cats.length];
      await p.addTransaction(AppTransaction(
        id: 'pf_t$i',
        type: i % 5 == 0 ? 'income' : 'expense',
        amount: 45.0 + (i * 7) % 380,
        description: 'probe row $i',
        accountId: i.isEven ? 'pf_bank' : 'pf_card',
        categoryId: cat,
        date: now.subtract(Duration(days: i % 45)),
        currency: 'EGP',
      ));
    }
    await p.load();
  }

  /// One measured screen.
  ///
  /// The numbers come from the engine's own [FrameTiming] stream, not from
  /// `traceAction`: that opens a timeline over the VM service, and on the
  /// Android emulator the app cannot reach it - the first run of this probe
  /// died on a socket connect inside `enableTimeline` before it measured
  /// anything. FrameTiming is the same data a release build reports and it
  /// needs no connection.
  Future<void> probe(
      WidgetTester tester, String key, Future<void> Function() body) async {
    final samples = <FrameTiming>[];
    void collect(List<FrameTiming> timings) => samples.addAll(timings);
    SchedulerBinding.instance.addTimingsCallback(collect);
    await body();
    // Two frames after the work, so the last painted frame's timing is
    // delivered before the callback comes off.
    await frames(tester, 4);
    SchedulerBinding.instance.removeTimingsCallback(collect);

    if (samples.isEmpty) {
      debugPrint('PERF $key: no frames reported');
      return;
    }
    final build = samples.map((t) => t.buildDuration.inMicroseconds / 1000).toList();
    final raster = samples.map((t) => t.rasterDuration.inMicroseconds / 1000).toList();
    double avg(List<double> v) => v.reduce((a, b) => a + b) / v.length;
    double worst(List<double> v) => v.reduce((a, b) => a > b ? a : b);
    final totals = List<double>.generate(
        samples.length, (i) => build[i] > raster[i] ? build[i] : raster[i]);
    totals.sort();
    double pct(List<double> sorted, double p) =>
        sorted[((sorted.length - 1) * p).round()];
    final over16 = totals.where((t) => t > 16.67).length;
    final over32 = totals.where((t) => t > 32).length;
    debugPrint('PERF $key frames=${samples.length} '
        'build_avg=${avg(build).toStringAsFixed(2)}ms '
        'build_worst=${worst(build).toStringAsFixed(2)}ms '
        'raster_avg=${avg(raster).toStringAsFixed(2)}ms '
        'raster_worst=${worst(raster).toStringAsFixed(2)}ms '
        'p90=${pct(totals, 0.90).toStringAsFixed(2)}ms '
        'over16=${over16}(${(100 * over16 / totals.length).toStringAsFixed(0)}%) '
        'over32=$over32');
  }

  Future<void> tapTab(WidgetTester tester, int index) async {
    final destinations = find.byType(NavigationDestination);
    if (destinations.evaluate().length <= index) {
      debugPrint('PROBE: no destination at $index');
      return;
    }
    await tester.tap(destinations.at(index));
    await frames(tester, 20);
  }

  testWidgets('speed probe: the screens a person lives in', (tester) async {
    // Frames as a person's finger makes them, not as a test's pump makes them.
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    final p = await boot(tester);
    await seed(p);
    await frames(tester, 20);

    // 0. The baseline: a bare screen with one line of text, drawn by the same
    // engine on the same machine. Without it there is no way to tell the app's
    // own cost from what the emulator spends before the app draws anything -
    // and on software GL that floor can be most of the number.
    await probe(tester, '00_blank', () async {
      final nav = Navigator.of(tester.element(find.byType(Scaffold).first));
      nav.push(MaterialPageRoute(
          builder: (_) => const Scaffold(
                backgroundColor: Color(0xFF0A0A0A),
                body: Center(child: Text('baseline')),
              )));
      await frames(tester, 20);
    });
    Navigator.of(tester.element(find.byType(Scaffold).first)).pop();
    await frames(tester, 10);

    // 1. Home: the first screen, with its cards and its list.
    await probe(tester, '01_home', () async {
      await frames(tester, 20);
      await scrollFirstList(tester);
    });

    // 2. Transactions: the list and its day rows.
    await probe(tester, '02_transactions', () async {
      await tapTab(tester, 1);
      await waitFor(tester, find.byType(Scaffold));
      await frames(tester, 10);
      await scrollFirstList(tester, moves: 12);
    });

    // 3. The entry card, opened from the floating button.
    await probe(tester, '03_entry_card', () async {
      final fab = find.byType(FloatingActionButton);
      if (fab.evaluate().isEmpty) {
        debugPrint('PROBE: no floating action button on this screen');
        return;
      }
      await tester.tap(fab.first);
      final opened = await waitFor(tester, find.byType(AddTransactionScreen));
      if (!opened) return;
      await frames(tester, 30);
    });

    // The same sheet once it has settled. A sheet's cost is not one thing:
    // the entrance animates a full-screen blur over 260ms, and what it costs
    // afterwards is the resting screen. Measuring only the opening reads the
    // animation as the screen, which is how a first-frame spike gets blamed on
    // a widget that is not drawing anything.
    await probe(tester, '03b_entry_card_settled', () async {
      await frames(tester, 40);
      await frames(tester, 20);
    });

    // Back to the shell before the next screen: a pushed route would sit over
    // everything the next step taps.
    final pop = find.byTooltip('Back');
    if (pop.evaluate().isNotEmpty) {
      await tester.tap(pop.first);
      await frames(tester, 20);
    } else {
      Navigator.of(tester.element(find.byType(Scaffold).first)).pop();
      await frames(tester, 20);
    }

    // 4. The cards deck, from the Accounts tab and its Cards inner tab.
    await probe(tester, '04_accounts_deck', () async {
      await tapTab(tester, 2);
      await frames(tester, 20);
      final cardsTab = find.text('Cards');
      if (cardsTab.evaluate().isNotEmpty) {
        await tester.tap(cardsTab.first);
        await frames(tester, 20);
      } else {
        debugPrint('PROBE: no Cards tab on the accounts screen');
      }
      // Swiping the deck is the interaction that costs: it rebuilds the stack
      // and re-blurs the card behind it.
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(Scaffold).last, const Offset(-220, 0));
        await frames(tester, 20);
      }
    });

    // 5. Analysis and its Wrapped tab.
    await probe(tester, '05_analysis', () async {
      await tapTab(tester, 3);
      await frames(tester, 20);
      await scrollFirstList(tester, moves: 6);
    });

    await probe(tester, '06_wrapped', () async {
      final wrappedTab = find.text('Wrapped');
      if (wrappedTab.evaluate().isEmpty) {
        debugPrint('PROBE: no Wrapped tab on this screen');
        return;
      }
      await tester.tap(wrappedTab.first);
      await frames(tester, 30);
      await scrollFirstList(tester, moves: 6);
    });

    debugPrint('PROBE complete: ${p.accounts.length} accounts, '
        '${p.transactions.length} transactions');
  });
}
