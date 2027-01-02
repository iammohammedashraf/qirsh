// What a plan actually costs across a window. The fixture is the one the
// arithmetic was checked by hand against, so a wrong figure here is a wrong
// figure on the screen.
import 'package:expensy/models/models.dart';
import 'package:expensy/utils/recurring_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

RecurringPayment plan({
  required String id,
  required double amount,
  required DateTime next,
  int freqVal = 1,
  String freqUnit = 'months',
  DateTime? end,
  String type = 'subscription',
  int paid = 0,
}) =>
    RecurringPayment(
      id: id,
      name: id,
      accountId: 'acc',
      categoryId: 'cat',
      amount: amount,
      paymentType: 'expense',
      freqVal: freqVal,
      freqUnit: freqUnit,
      startDate: DateTime(2026, 1, 1),
      nextDate: next,
      endDate: end,
      paidPayments: paid,
      reminderEnabled: false,
      reminderTime: '09:00',
      earlyReminderEnabled: false,
      notes: '',
      recurringType: type,
      autoPayEnabled: false,
      autoPayTime: '09:00',
    );

void main() {
  // The clamp belongs to the payment a month cannot hold, not to the series.
  // Stepping off the previous date carried it forward: a plan on the 29th was
  // clamped to the 28th in February and stayed there, and its thirteenth
  // monthly payment then fell a day inside a twelve-month window, which made
  // the Recurring screen's yearly figure over-state by one payment.
  test('a plan on the 31st comes back to the 31st after a short month', () {
    final r = plan(id: 'r_31', amount: 100, next: DateTime(2027, 1, 31));
    final due = dueDatesIn(r, DateTime(2027, 1, 1), DateTime(2027, 6, 30, 23, 59));
    expect(due.map((d) => '${d.year}-${d.month}-${d.day}').toList(),
        ['2027-1-31', '2027-2-28', '2027-3-31', '2027-4-30', '2027-5-31', '2027-6-30']);
  });

  test('a plan on the 29th keeps twelve payments in twelve months', () {
    final r = plan(id: 'r_29', amount: 500, next: DateTime(2027, 12, 29));
    final window = yearBounds(DateTime(2027, 12, 29));
    final due = dueDatesIn(r, window.from, window.to);
    expect(due.length, 12,
        reason: 'the thirteenth payment is the anniversary itself, one second '
            'past the window');
    expect(due.last, DateTime(2028, 11, 29));
  });

  final today = DateTime(2026, 12, 1);
  final month = monthBounds(today);
  final year = yearBounds(today);

  double amountOf(RecurringPayment r) => r.amount;

  test('a subscription contributes twelve payments, and this month one', () {
    final sub = plan(id: 'sub', amount: 500, next: DateTime(2026, 12, 1));
    expect(dueDatesIn(sub, month.from, month.to).length, 1);
    expect(dueDatesIn(sub, year.from, year.to).length, 12);
  });

  test('an instalment contributes only the payments it has left', () {
    final tnt = plan(
      id: 'tnt',
      amount: 175.50,
      next: DateTime(2027, 1, 1),
      end: DateTime(2027, 1, 1),
      type: 'installment',
      paid: 2,
    );
    expect(dueDatesIn(tnt, month.from, month.to), isEmpty,
        reason: 'the payment it still owes falls in January');
    expect(dueDatesIn(tnt, year.from, year.to).length, 1,
        reason: 'one payment left, counted once');
  });

  test('a quarterly plan takes nothing in the months it is not due', () {
    final quarterly = plan(
        id: 'q', amount: 900, next: DateTime(2026, 12, 1), freqVal: 3);
    expect(dueDatesIn(quarterly, month.from, month.to).length, 1);
    expect(dueDatesIn(quarterly, year.from, year.to).length, 4);
    final jan = monthBounds(DateTime(2027, 1, 15));
    expect(dueDatesIn(quarterly, jan.from, jan.to), isEmpty,
        reason: 'a quiet month is empty, not an average');
  });

  test('the fixture totals match the hand-computed figures', () {
    final plans = [
      plan(id: 'sub', amount: 500, next: DateTime(2026, 12, 1)),
      plan(
          id: 'tnt',
          amount: 175.50,
          next: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 1),
          type: 'installment',
          paid: 2),
      plan(id: 'q', amount: 900, next: DateTime(2026, 12, 1), freqVal: 3),
      plan(
          id: 'w',
          amount: 100,
          next: DateTime(2026, 12, 7),
          freqVal: 1,
          freqUnit: 'weeks'),
      plan(
          id: 'done',
          amount: 75,
          next: DateTime(2026, 6, 1),
          end: DateTime(2026, 9, 1),
          type: 'installment',
          paid: 4),
    ];
    final yearTotal =
        scheduledTotal(plans, year.from, year.to, amountOf: amountOf);
    final monthTotal =
        scheduledTotal(plans, month.from, month.to, amountOf: amountOf);
    expect(yearTotal, closeTo(6000 + 175.50 + 3600 + 5200, 0.01));
    expect(monthTotal, closeTo(500 + 900 + 400, 0.01));
  });

  test('an ended plan contributes nothing at all', () {
    final done = plan(
        id: 'done',
        amount: 75,
        next: DateTime(2026, 6, 1),
        end: DateTime(2026, 9, 1),
        type: 'installment',
        paid: 4);
    expect(dueDatesIn(done, year.from, year.to), isEmpty);
  });
}
