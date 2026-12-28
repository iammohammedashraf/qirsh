// What a calendar day spent, and how strongly it carries that colour.
//
// The calendar's tint and the day sheet's headline are one figure read twice:
// `daySpend` is the only place that decides what a day spent. This test states
// that definition on the shapes the app really stores - an expense with the fee
// it carried, a transfer stored as two legs plus a fee, and money coming in -
// so a day can never be tinted by one rule and totalled by another.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/calendar_heat.dart';

final DateTime _day = DateTime(2026, 12, 20);

AppTransaction _tx(
  String id,
  String type,
  double amount, {
  DateTime? date,
  String categoryId = 'cat_food',
  String? feeGroupId,
  String? transferGroupId,
  String currency = '',
}) =>
    AppTransaction(
      id: id,
      type: type,
      amount: amount,
      description: id,
      accountId: 'acc_cib',
      categoryId: categoryId,
      date: date ?? _day.add(const Duration(hours: 10)),
      currency: currency,
      feeGroupId: feeGroupId,
      transferGroupId: transferGroupId,
    );

double _toMain(AppTransaction t) => t.amount;

void main() {
  group('what a day spent', () {
    test('an expense counts with the fee it carried', () {
      final all = [
        _tx('exp', 'expense', 250),
        _tx('fee', 'expense', 10,
            categoryId: 'sys_extra_fee', feeGroupId: 'xfee:exp'),
      ];
      expect(daySpend(all, _day, toMain: _toMain), 260,
          reason: 'the fee belongs inside the payment that carried it');
    });

    test('a movement between his own accounts is not spending, only its fee',
        () {
      final all = [
        _tx('out', 'expense', 500,
            categoryId: 'sys_transfer', transferGroupId: 'g1'),
        _tx('in', 'income', 500,
            categoryId: 'sys_transfer', transferGroupId: 'g1'),
        _tx('tfee', 'expense', 5,
            categoryId: 'sys_transfer_fee', feeGroupId: 'g1'),
      ];
      expect(daySpend(all, _day, toMain: _toMain), 5,
          reason: 'moving his own money costs the fee and nothing else');
    });

    test('a transfer with no fee spent nothing', () {
      final all = [
        _tx('out', 'expense', 500,
            categoryId: 'sys_transfer', transferGroupId: 'g2'),
        _tx('in', 'income', 500,
            categoryId: 'sys_transfer', transferGroupId: 'g2'),
      ];
      expect(daySpend(all, _day, toMain: _toMain), 0);
    });

    test('money coming in is not spending', () {
      final all = [
        _tx('salary', 'income', 2000, categoryId: 'cat_salary'),
        _tx('exp', 'expense', 40),
      ];
      expect(daySpend(all, _day, toMain: _toMain), 40);
    });

    test('a day with nothing on it spent nothing', () {
      final all = [_tx('exp', 'expense', 250, date: DateTime(2026, 12, 21, 9))];
      expect(daySpend(all, _day, toMain: _toMain), 0,
          reason: 'another day is not this day');
    });

    test('two currencies on one day are one figure', () {
      final all = [
        _tx('egp', 'expense', 100),
        _tx('usd', 'expense', 10, currency: 'USD'),
      ];
      // 10 USD at 50 EGP, the rate this test states rather than reads.
      double toMain(AppTransaction t) =>
          t.currency == 'USD' ? t.amount * 50 : t.amount;
      expect(daySpend(all, _day, toMain: toMain), 600);
    });
  });

  group('a month of them', () {
    test('holds only the days that spent something, by day of the month', () {
      final all = [
        _tx('a', 'expense', 100, date: DateTime(2026, 12, 3, 9)),
        _tx('b', 'expense', 50, date: DateTime(2026, 12, 3, 20)),
        _tx('c', 'expense', 75, date: DateTime(2026, 12, 9, 12)),
        _tx('d', 'expense', 999, date: DateTime(2026, 11, 30, 12)),
      ];
      final map = monthSpend(all, DateTime(2026, 12, 1), toMain: _toMain);
      expect(map, {3: 150, 9: 75},
          reason: 'two expenses on one day are that day; last month is not');
    });
  });

  group('how strongly a day carries its colour', () {
    test('nothing for a day that spent nothing', () {
      expect(heatOf(0, 1000), 0);
    });

    test('one for the heaviest day of the month', () {
      expect(heatOf(1000, 1000), 1);
    });

    test('a light day stays visible beside a heavy one', () {
      // A tenth of the heaviest day reads a third as strong, not a tenth: on a
      // linear scale a 200 day beside a 2,000 day is indistinguishable from an
      // empty one.
      expect(heatOf(200, 2000), closeTo(0.316, 0.001));
    });

    test('a day heavier than the month it is in is clamped, not overflowing',
        () {
      expect(heatOf(5000, 1000), 1);
    });
  });
}
