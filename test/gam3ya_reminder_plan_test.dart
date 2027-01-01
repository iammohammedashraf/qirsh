// test/gam3ya_reminder_plan_test.dart
//
// The reminder for a circle's next unsettled contribution. Every case hands
// the planner its own "now", so nothing here depends on the day it runs, and a
// contribution that is already late is checked to still speak rather than
// slip to the following period.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/gam3ya_reminder_plan.dart';

Gam3ya circle({
  int monthsPaid = 0,
  int duration = 10,
  int startDay = 5,
  String frequency = 'monthly',
  String reminderTime = '09:00',
  bool reminderEnabled = true,
}) =>
    Gam3ya(
      id: 'g1',
      name: 'Family circle',
      monthlyAmount: 500,
      durationMonths: duration,
      startDate: DateTime(2026, 1, startDay),
      monthsPaid: monthsPaid,
      frequency: frequency,
      reminderTime: reminderTime,
      reminderEnabled: reminderEnabled,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('gam3yaReminderPlan', () {
    test('a period still ahead speaks on its own due date', () {
      final plan = gam3yaReminderPlan(
        circle(),
        const <int>{},
        DateTime(2026, 1, 1, 11),
      )!;

      expect(plan.periodIndex, 0);
      expect(plan.dueDate, DateTime(2026, 1, 5));
      expect(plan.speakAt, DateTime(2026, 1, 5, 9));
      expect(plan.overdue, isFalse);
    });

    test('a settled period is skipped for the next one', () {
      final plan = gam3yaReminderPlan(
        circle(),
        const <int>{0, 1},
        DateTime(2026, 1, 1, 11),
      )!;

      expect(plan.periodIndex, 2);
      expect(plan.dueDate, DateTime(2026, 3, 5));
    });

    test('a pre-tracking period is never reminded about', () {
      final plan = gam3yaReminderPlan(
        circle(monthsPaid: 3),
        const <int>{},
        DateTime(2026, 1, 1, 11),
      )!;

      expect(plan.periodIndex, 3);
      expect(plan.dueDate, DateTime(2026, 4, 5));
    });

    test('a late contribution still speaks today, and says it is late', () {
      final plan = gam3yaReminderPlan(
        circle(),
        const <int>{0, 1},
        DateTime(2026, 3, 10, 11),
      )!;

      expect(plan.overdue, isTrue);
      expect(plan.speakAt, DateTime(2026, 3, 10, 11, 1));
      expect(plan.speakAt.isAfter(DateTime(2026, 3, 10, 11)), isTrue);
    });

    test('a late contribution speaks before its own reminder time when the '
        'day has only just started', () {
      final plan = gam3yaReminderPlan(
        circle(),
        const <int>{0, 1},
        DateTime(2026, 3, 10, 8),
      )!;

      expect(plan.overdue, isTrue);
      expect(plan.speakAt, DateTime(2026, 3, 10, 8, 1));
    });

    test('a contribution due today whose reminder time has gone speaks within '
        'the minute and is not called late', () {
      final plan = gam3yaReminderPlan(
        circle(),
        const <int>{},
        DateTime(2026, 1, 5, 10),
      )!;

      expect(plan.overdue, isFalse);
      expect(plan.speakAt, DateTime(2026, 1, 5, 10, 1));
    });

    test('every period settled means no reminder at all', () {
      expect(
        gam3yaReminderPlan(
          circle(duration: 2),
          const <int>{0, 1},
          DateTime(2026, 1, 1, 11),
        ),
        isNull,
      );
    });

    test('a month too short for the start day clamps to its last day', () {
      final plan = gam3yaReminderPlan(
        circle(startDay: 31),
        const <int>{0},
        DateTime(2026, 1, 1, 11),
      )!;

      // January 31, then February 28.
      expect(plan.dueDate, DateTime(2026, 2, 28));
    });

    test('a weekly circle steps by seven days', () {
      final plan = gam3yaReminderPlan(
        circle(frequency: 'weekly'),
        const <int>{0, 1},
        DateTime(2026, 1, 1, 11),
      )!;

      expect(plan.dueDate, DateTime(2026, 1, 19));
    });

    test('an unreadable reminder time falls back to nine in the morning', () {
      final plan = gam3yaReminderPlan(
        circle(reminderTime: ''),
        const <int>{},
        DateTime(2026, 1, 1, 11),
      )!;

      expect(plan.speakAt, DateTime(2026, 1, 5, 9));
    });
  });

  group('the circle starts reminding him', () {
    test('a new circle has its reminder switch on', () {
      expect(circle().reminderEnabled, isTrue);
    });
  });
}
