// test/month_review_test.dart
//
// The four answers the centre of Analysis gives. Each case supplies its own
// "now", so nothing depends on the day the suite runs.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/month_review.dart';

AppTransaction tx({
  required String id,
  required double amount,
  required DateTime date,
  String type = 'expense',
  String accountId = 'a1',
}) =>
    AppTransaction(
      id: id,
      type: type,
      amount: amount,
      description: 'row $id',
      accountId: accountId,
      categoryId: 'c1',
      date: date,
      currency: 'EGP',
    );

final DateTime now = DateTime(2026, 3, 10, 12);

void main() {
  test('this month against last month, and the change as a share', () {
    final review = monthReview(
      transactions: [
        tx(id: 'a', amount: 100, date: DateTime(2026, 3, 2)),
        tx(id: 'b', amount: 150, date: DateTime(2026, 3, 9)),
        tx(id: 'c', amount: 500, date: DateTime(2026, 2, 4)),
      ],
      month: now,
      now: now,
    );

    expect(review.thisMonth.expense, 250);
    expect(review.lastMonth.expense, 500);
    expect(review.expenseChange, -250);
    expect(review.expenseChangeRatio, closeTo(-0.5, 1e-9));
  });

  test('a month with nothing before it has no share to state', () {
    final review = monthReview(
      transactions: [tx(id: 'a', amount: 100, date: DateTime(2026, 3, 2))],
      month: now,
      now: now,
    );

    expect(review.lastMonth.expense, 0);
    expect(review.expenseChangeRatio, isNull,
        reason: 'a share of nothing is not a number');
  });

  test('the daily average is over the days that have happened', () {
    final review = monthReview(
      transactions: [tx(id: 'a', amount: 300, date: DateTime(2026, 3, 2))],
      month: now,
      now: now,
    );

    expect(review.elapsedDays, 10);
    expect(review.dailyAverage, 30);
  });

  test('a finished month averages over all of it', () {
    final review = monthReview(
      transactions: [tx(id: 'a', amount: 280, date: DateTime(2026, 2, 2))],
      month: DateTime(2026, 2, 1),
      now: now,
    );

    expect(review.elapsedDays, 28);
    expect(review.dailyAverage, 10);
  });

  test('a month that has not started has no average and no pace', () {
    final review = monthReview(
      transactions: const [],
      month: DateTime(2026, 4, 1),
      now: now,
    );

    expect(review.elapsedDays, 0);
    expect(review.dailyAverage, 0);
    expect(review.projectedExpense, 0);
    expect(review.projectionIsPace, isFalse);
  });

  test('the biggest expense is the largest single one, not a sum', () {
    final review = monthReview(
      transactions: [
        tx(id: 'a', amount: 100, date: DateTime(2026, 3, 2)),
        tx(id: 'b', amount: 900, date: DateTime(2026, 3, 5)),
        tx(id: 'c', amount: 400, date: DateTime(2026, 3, 6)),
      ],
      month: now,
      now: now,
    );

    expect(review.biggestExpense?.id, 'b');
  });

  test('income is not a candidate for the biggest expense', () {
    final review = monthReview(
      transactions: [
        tx(id: 'a', amount: 100, date: DateTime(2026, 3, 2)),
        tx(id: 'salary', amount: 9000, date: DateTime(2026, 3, 1), type: 'income'),
      ],
      month: now,
      now: now,
    );

    expect(review.biggestExpense?.id, 'a');
  });

  test('a month in progress projects from its own pace', () {
    final review = monthReview(
      transactions: [tx(id: 'a', amount: 300, date: DateTime(2026, 3, 2))],
      month: now,
      now: now,
    );

    expect(review.projectionIsPace, isTrue);
    // 300 over 10 days of a 31-day month.
    expect(review.projectedExpense, closeTo(930, 1e-9));
  });

  test('a finished month projects nothing: it states what it spent', () {
    final review = monthReview(
      transactions: [tx(id: 'a', amount: 300, date: DateTime(2026, 2, 2))],
      month: DateTime(2026, 2, 1),
      now: now,
    );

    expect(review.projectionIsPace, isFalse);
    expect(review.projectedExpense, 300);
  });

  test('an account filter narrows every figure', () {
    final review = monthReview(
      transactions: [
        tx(id: 'a', amount: 100, date: DateTime(2026, 3, 2)),
        tx(id: 'b', amount: 700, date: DateTime(2026, 3, 3), accountId: 'a2'),
      ],
      month: now,
      now: now,
      accountId: 'a1',
    );

    expect(review.thisMonth.expense, 100);
    expect(review.biggestExpense?.id, 'a');
  });
}
