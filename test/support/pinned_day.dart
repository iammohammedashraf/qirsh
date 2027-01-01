// The day the clock-dependent tests are pinned to.
//
// A fixture built as "today minus two days" falls into the previous month
// whenever the suite runs on the first days of a month, and a screen that
// opens on the current month then reads empty. The fixture and the app each
// read the clock, so pinning one of them only moves the disagreement. Both
// read this one now: `withPinnedDay` fixes the clock for the body, and the
// app's period path reads `clock.now()`.
//
// The day itself: 20 December 2026, the middle of a month with 31 days, far
// enough from both ends that a row placed a few days before it stays inside
// the month. A failure that names a figure is the figure for that day.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime kPinnedToday = DateTime(2026, 12, 20, 9);

/// Runs [body] with the clock fixed at [kPinnedToday].
Future<T> withPinnedDay<T>(Future<T> Function() body) =>
    withClock(Clock.fixed(kPinnedToday), body);

/// [testWidgets] with the clock fixed at [kPinnedToday].
///
/// A test that draws a screen reads the clock twice: once to build its fixture
/// and once inside the screen. This pins both, so the two cannot disagree.
void pinnedTestWidgets(
        String description, Future<void> Function(WidgetTester) body) =>
    testWidgets(description, (tester) => withPinnedDay(() => body(tester)));

/// [test] with the clock fixed at [kPinnedToday], for the plain unit tests that
/// read the clock without drawing anything.
void pinnedTest(String description, Future<void> Function() body) =>
    test(description, () => withPinnedDay(body));
