// The one rule for "which statement is current", used by the card page and by
// the reader when it stores the figure a bank message carried.
//
// The point of these cases is the edges: a card with no statement day (the
// page used to fall back to the first of the month and still must), a day the
// month does not have, and January, where "last month" is last year.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

Account _card({int? statementDay}) => Account(
      id: 'card1',
      name: 'CIB Credit',
      type: 'credit',
      balance: -500,
      currency: 'EGP',
      colorValue: 0xFF8E24AA,
      cardNumberLast4: '4821',
      statementDay: statementDay,
      dueDay: 10,
      creditLimit: 20000,
    );

void main() {
  test('after the statement day, this month\'s statement is the current one',
      () {
    final closed = cardStatementDateFor(_card(statementDay: 25),
        DateTime(2026, 12, 27));
    expect(closed, DateTime(2026, 12, 25));
  });

  test('before the statement day, last month\'s is still the current one', () {
    final closed = cardStatementDateFor(_card(statementDay: 25),
        DateTime(2026, 12, 20));
    expect(closed, DateTime(2026, 11, 25));
  });

  test('on the statement day itself the statement has closed', () {
    final closed = cardStatementDateFor(_card(statementDay: 25),
        DateTime(2026, 12, 25));
    expect(closed, DateTime(2026, 12, 25));
  });

  test('January looks back into the year before', () {
    final closed = cardStatementDateFor(_card(statementDay: 25),
        DateTime(2027, 1, 3));
    expect(closed, DateTime(2026, 12, 25));
  });

  test('a day the month does not have is clamped to its last day', () {
    // 31 in February is the 28th, and the same rule applies to the month
    // before it rather than throwing or rolling into March.
    expect(cardStatementDateFor(_card(statementDay: 31), DateTime(2027, 3, 5)),
        DateTime(2027, 2, 28));
    expect(cardStatementDateFor(_card(statementDay: 31), DateTime(2027, 3, 1)),
        DateTime(2027, 2, 28));
    expect(cardStatementDateFor(_card(statementDay: 31), DateTime(2027, 2, 27)),
        DateTime(2027, 1, 31));
  });

  test('a card with no statement day falls back to the first of the month', () {
    // This is the case the card page handled before the rule was shared, and
    // the rule keeps it: no statement day is not an error, it is a card whose
    // cycle is the calendar month.
    expect(cardStatementDateFor(_card(), DateTime(2026, 12, 27)),
        DateTime(2026, 12, 1));
    expect(cardStatementDateFor(_card(), DateTime(2026, 12, 1)),
        DateTime(2026, 12, 1));
  });
}
