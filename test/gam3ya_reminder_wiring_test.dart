// test/gam3ya_reminder_wiring_test.dart
//
// A reminder is only real if something arms it. جمعية used to be scheduled
// exactly once - when a circle was added or edited - so a circle already in the
// app reminded him of nothing, whatever its switch said. This guard reads the
// provider and refuses a boot path that stops arming the circles.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('lib/providers/app_provider.dart').readAsStringSync();

  test('the boot pass arms جمعية circles', () {
    final start = source.indexOf('Future<void> load(');
    expect(start, greaterThan(-1), reason: 'load() is where boot happens');
    final boot = source.substring(start, source.indexOf('startAutoPayTimer();', start));
    expect(boot, contains('rescheduleAllGam3ya('));
  });

  test('every pass that re-arms the other families re-arms the circles too',
      () {
    final reschedules = 'rescheduleAllLoans('.allMatches(source).length;
    expect(reschedules, greaterThan(1));
    expect('rescheduleAllGam3ya('.allMatches(source).length, reschedules);
  });

  test('a circle reminder is scheduled from a plan, never a bare date', () {
    expect(source, isNot(contains('scheduleGam3yaReminder(g, next')));
    expect(source, contains('gam3yaReminderPlan(g,'));
  });
}
