// test/instalment_reminder_plan_test.dart
//
// When an instalment plan's reminder speaks. Every case hands the planner its
// own "now", so nothing here depends on the day it runs, and a payment that is
// already late is checked to still speak rather than vanish.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/instalment_reminder_plan.dart';

RecurringPayment plan({
  required DateTime nextDate,
  DateTime? endDate,
  int paidPayments = 0,
  bool early = false,
  String reminderTime = '09:00',
  String type = 'installment',
}) =>
    RecurringPayment(
      id: 'p1',
      name: 'Laptop',
      accountId: 'a1',
      categoryId: 'c1',
      amount: 1200,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(2026, 1, 10),
      nextDate: nextDate,
      endDate: endDate,
      paidPayments: paidPayments,
      reminderEnabled: true,
      reminderTime: reminderTime,
      earlyReminderEnabled: early,
      recurringType: type,
    );

void main() {
  group('instalmentReminderPlan', () {
    test('a payment still ahead speaks on its own day', () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10)),
        DateTime(2026, 1, 1, 11),
        leadDays: 2,
      )!;

      expect(p.dueMoment, DateTime(2026, 1, 10, 9));
      expect(p.advanceMoment, isNull);
      expect(p.overdue, isFalse);
    });

    test('a plan that asks for an advance notice gets one at the shared lead',
        () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10), early: true),
        DateTime(2026, 1, 1, 11),
        leadDays: 2,
      )!;

      expect(p.advanceMoment, DateTime(2026, 1, 8, 9));
      expect(p.dueMoment, DateTime(2026, 1, 10, 9));
    });

    test('a lead of zero means no advance notice', () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10), early: true),
        DateTime(2026, 1, 1, 11),
        leadDays: 0,
      )!;

      expect(p.advanceMoment, isNull);
    });

    test('an advance notice whose day has gone speaks now, before the due day',
        () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 3), early: true),
        DateTime(2026, 1, 2, 11),
        leadDays: 2,
      )!;

      expect(p.advanceMoment, DateTime(2026, 1, 2, 11, 1));
      expect(p.dueMoment, DateTime(2026, 1, 3, 9));
    });

    test('a late payment still speaks today, and says it is late', () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10)),
        DateTime(2026, 1, 14, 11),
        leadDays: 2,
      )!;

      expect(p.overdue, isTrue);
      expect(p.dueMoment, DateTime(2026, 1, 14, 11, 1));
    });

    test('a late payment says it once: no advance notice beside it', () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10), early: true),
        DateTime(2026, 1, 14, 11),
        leadDays: 2,
      )!;

      expect(p.overdue, isTrue);
      expect(p.advanceMoment, isNull);
    });

    test('a payment due today whose time has gone speaks within the minute and '
        'is not called late', () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10)),
        DateTime(2026, 1, 10, 12),
        leadDays: 2,
      )!;

      expect(p.overdue, isFalse);
      expect(p.dueMoment, DateTime(2026, 1, 10, 12, 1));
    });

    test('a plan with nothing left to bill has no reminder', () {
      expect(
        instalmentReminderPlan(
          plan(
            nextDate: DateTime(2026, 1, 10),
            endDate: DateTime(2025, 12, 10),
            paidPayments: 6,
          ),
          DateTime(2026, 1, 1, 11),
          leadDays: 2,
        ),
        isNull,
      );
    });

    test('a subscription is not this planner\'s business', () {
      expect(
        instalmentReminderPlan(
          plan(nextDate: DateTime(2026, 1, 10), type: 'subscription'),
          DateTime(2026, 1, 1, 11),
          leadDays: 2,
        ),
        isNull,
      );
    });

    test('an unreadable reminder time falls back to nine in the morning', () {
      final p = instalmentReminderPlan(
        plan(nextDate: DateTime(2026, 1, 10), reminderTime: ''),
        DateTime(2026, 1, 1, 11),
        leadDays: 2,
      )!;

      expect(p.dueMoment, DateTime(2026, 1, 10, 9));
    });
  });
}
