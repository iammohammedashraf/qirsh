// test/loan_reminder_plan_test.dart
//
// A loan's payment day that has gone by used to move the reminder to next
// month, which reads as though the app had nothing to say about a payment he
// still owes. The plan never lands in the past now, and says when it is late.
// Every case hands the planner its own "now".
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/loan_reminder_plan.dart';

Loan loan({
  int reminderDay = 5,
  String reminderTime = '09:00',
  bool reminder = true,
  bool settled = false,
  DateTime? startDate,
}) =>
    Loan(
      id: 'l1',
      name: 'Car',
      principal: 60000,
      startDate: startDate ?? DateTime(2026, 1, 1),
      endDate: DateTime(2028, 1, 1),
      reminderEnabled: reminder,
      reminderDay: reminderDay,
      reminderTime: reminderTime,
      isSettled: settled,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  test('a payment day still ahead speaks on its own day', () {
    final plan = loanReminderPlan(loan(), DateTime(2026, 3, 2, 11))!;

    expect(plan.dueDate, DateTime(2026, 3, 5));
    expect(plan.dueMoment, DateTime(2026, 3, 5, 9));
    expect(plan.overdue, isFalse);
  });

  test('a payment day already gone speaks now, and says it is late', () {
    final plan = loanReminderPlan(loan(), DateTime(2026, 3, 10, 11))!;

    expect(plan.overdue, isTrue);
    expect(plan.dueMoment, DateTime(2026, 3, 10, 11, 1));
  });

  test('a payment due today whose time has gone is not called late', () {
    final plan = loanReminderPlan(loan(), DateTime(2026, 3, 5, 12))!;

    expect(plan.overdue, isFalse);
    expect(plan.dueMoment, DateTime(2026, 3, 5, 12, 1));
  });

  test('a loan that has not reached its first instalment is not behind', () {
    // Entered on the 24th with the default day of 1: the 1st of this month
    // cannot have been its payment.
    final plan = loanReminderPlan(
      loan(reminderDay: 1, startDate: DateTime(2026, 3, 24)),
      DateTime(2026, 3, 25, 11),
    )!;

    expect(plan.overdue, isFalse);
    expect(plan.dueDate, DateTime(2026, 4, 1));
    expect(plan.dueMoment, DateTime(2026, 4, 1, 9));
  });

  test('a day past the month\'s end clamps to the last day', () {
    final plan = loanReminderPlan(
      loan(reminderDay: 31),
      DateTime(2026, 2, 1, 11),
    )!;

    expect(plan.dueDate, DateTime(2026, 2, 28));
  });

  test('a settled loan has no plan', () {
    expect(loanReminderPlan(loan(settled: true), DateTime(2026, 3, 2, 11)),
        isNull);
  });

  test('a loan with its reminder off has no plan', () {
    expect(loanReminderPlan(loan(reminder: false), DateTime(2026, 3, 2, 11)),
        isNull);
  });
}
