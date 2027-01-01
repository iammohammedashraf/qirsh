// test/reminder_audit_test.dart
//
// What the audit says a family will do. The point of the sheet is that a
// switch that is on while nothing is armed reads as "nothing to remind", not as
// "on" - so most of these cases are about what an on switch says when it has
// nothing behind it.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/reminder_audit.dart';

final DateTime now = DateTime(2026, 3, 10, 11);

ReminderAuditRow family(ReminderAudit audit, String key) =>
    audit.families.firstWhere((f) => f.key == key);

Account card({
  double balance = -500,
  int? dueDay = 25,
  bool reminder = true,
}) =>
    Account(
      id: 'card1',
      name: 'CIB Credit',
      type: 'credit',
      balance: balance,
      colorValue: 4280265386,
      dueDay: dueDay,
      creditReminderEnabled: reminder,
      creditReminderTime: '09:00',
      createdAt: DateTime(2026, 1, 1),
    );

Loan loan({bool reminder = true, bool settled = false}) => Loan(
      id: 'l1',
      name: 'Car',
      principal: 1000,
      startDate: DateTime(2026, 1, 5),
      endDate: DateTime(2026, 12, 5),
      reminderEnabled: reminder,
      reminderDay: 5,
      reminderTime: '09:00',
      isSettled: settled,
      createdAt: DateTime(2026, 1, 1),
    );

RecurringPayment subscription({bool reminder = true}) => RecurringPayment(
      id: 'r1',
      name: 'Netflix',
      accountId: 'a1',
      categoryId: 'c1',
      amount: 200,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(2026, 1, 12),
      nextDate: DateTime(2026, 3, 12),
      reminderEnabled: reminder,
      reminderTime: '09:00',
    );

RecurringPayment plan({bool reminder = true}) => RecurringPayment(
      id: 'p1',
      name: 'Laptop',
      accountId: 'a1',
      categoryId: 'c1',
      amount: 1200,
      freqVal: 1,
      freqUnit: 'months',
      startDate: DateTime(2026, 1, 20),
      nextDate: DateTime(2026, 3, 20),
      endDate: DateTime(2026, 8, 20),
      reminderEnabled: reminder,
      reminderTime: '09:00',
      recurringType: 'installment',
    );

Gam3ya circle({bool reminder = true}) => Gam3ya(
      id: 'g1',
      name: 'Family circle',
      monthlyAmount: 500,
      durationMonths: 10,
      startDate: DateTime(2026, 1, 5),
      reminderEnabled: reminder,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  test('a switch on with nothing behind it says so', () {
    final audit = buildReminderAudit(ReminderAuditInput(now: now, leadDays: 2));

    expect(family(audit, 'cards').state, ReminderArmedState.nothingToRemind);
    expect(family(audit, 'loans').state, ReminderArmedState.nothingToRemind);
    expect(family(audit, 'recurring').state, ReminderArmedState.nothingToRemind);
    expect(family(audit, 'instalments').state,
        ReminderArmedState.nothingToRemind);
  });

  test('a switch off says off, whatever exists behind it', () {
    final audit = buildReminderAudit(ReminderAuditInput(
      now: now,
      leadDays: 2,
      cardsOn: false,
      accounts: [card()],
    ));

    final row = family(audit, 'cards');
    expect(row.state, ReminderArmedState.off);
    expect(row.itemCount, 1, reason: 'the count still says what is waiting');
    expect(row.nextAt, isNull);
  });

  test('a card that owes money arms the family at its own due day', () {
    final audit =
        buildReminderAudit(ReminderAuditInput(now: now, leadDays: 2, accounts: [card()]));

    final row = family(audit, 'cards');
    expect(row.state, ReminderArmedState.armed);
    expect(row.itemCount, 1);
    expect(row.nextAt, DateTime(2026, 3, 25, 9));
  });

  test('a card in credit is not something to remind about', () {
    final audit = buildReminderAudit(
        ReminderAuditInput(now: now, leadDays: 2, accounts: [card(balance: 120)]));

    expect(family(audit, 'cards').state, ReminderArmedState.nothingToRemind);
  });

  test('a loan arms the family and a settled one does not', () {
    final armed = buildReminderAudit(
        ReminderAuditInput(now: now, leadDays: 2, loanList: [loan()]));
    expect(family(armed, 'loans').state, ReminderArmedState.armed);
    // The loan scheduler moves to the next month once the day has gone by;
    // the audit states that rather than inventing a different answer.
    expect(family(armed, 'loans').nextAt, DateTime(2026, 4, 5, 9));

    final settled = buildReminderAudit(ReminderAuditInput(
        now: now, leadDays: 2, loanList: [loan(settled: true)]));
    expect(family(settled, 'loans').state, ReminderArmedState.nothingToRemind);
  });

  test('a subscription and a plan land in different families', () {
    final audit = buildReminderAudit(ReminderAuditInput(
      now: now,
      leadDays: 2,
      recurringList: [subscription(), plan()],
    ));

    expect(family(audit, 'recurring').itemCount, 1);
    expect(family(audit, 'recurring').nextAt, DateTime(2026, 3, 12, 9));
    expect(family(audit, 'instalments').itemCount, 1);
    expect(family(audit, 'instalments').nextAt, DateTime(2026, 3, 20, 9));
  });

  test('every circle is its own line, by its own name and switch', () {
    final audit = buildReminderAudit(ReminderAuditInput(
      now: now,
      leadDays: 2,
      gam3yaList: [circle(), circle(reminder: false)],
    ));

    expect(audit.circles.length, 2);
    expect(audit.circles.first.circleName, 'Family circle');
    expect(audit.circles.first.key, 'gam3ya:g1');
    expect(audit.circles.first.state, ReminderArmedState.armed);
    // The circle's March contribution is already late, so its reminder speaks
    // within the minute rather than slipping to April.
    expect(audit.circles.first.nextAt, DateTime(2026, 3, 10, 11, 1));
  });

  test('a circle whose family switch is off reads off', () {
    final audit = buildReminderAudit(ReminderAuditInput(
      now: now,
      leadDays: 2,
      gam3yaOn: false,
      gam3yaList: [circle()],
    ));

    expect(audit.circles.single.state, ReminderArmedState.off);
    expect(audit.anythingOff, isTrue);
  });

  test('budget alerts are an event, not a schedule', () {
    final audit = buildReminderAudit(ReminderAuditInput(now: now, leadDays: 2));

    expect(family(audit, 'budget').state, ReminderArmedState.onEvent);
    expect(family(audit, 'budget').nextAt, isNull);
  });

  test('the daily reminder is off until it is switched on', () {
    final off = buildReminderAudit(ReminderAuditInput(now: now, leadDays: 2));
    expect(family(off, 'daily').state, ReminderArmedState.off);

    final on = buildReminderAudit(ReminderAuditInput(
        now: now, leadDays: 2, dailyOn: true, dailyTime: '22:00'));
    expect(family(on, 'daily').state, ReminderArmedState.armed);
    expect(family(on, 'daily').nextAt, DateTime(2026, 3, 10, 22));
  });

  test('the earliest moment is the one stated when a family has several', () {
    final audit = buildReminderAudit(ReminderAuditInput(
      now: now,
      leadDays: 2,
      accounts: [card(dueDay: 25), card(dueDay: 15)],
    ));

    expect(family(audit, 'cards').itemCount, 2);
    expect(family(audit, 'cards').nextAt, DateTime(2026, 3, 15, 9));
  });
}
