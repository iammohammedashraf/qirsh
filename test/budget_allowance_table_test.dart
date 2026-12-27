// The allowance table: what a budget's allowance is made of, case by case.
//
// Written before the function, from the budgets he actually keeps: a monthly
// category budget, one with rollover on, one whose category carries a bill filed
// on its subcategory. Each case states base, rollover, effective, spent, bills
// still to come in the period, what is left, and what is genuinely spendable
// once the bills still due are set aside.
//
//   case                       base  roll  eff   spent  due   left   spendable
//   1 plain month              3000    0   3000   1200   400   1800   1400
//   2 carried surplus          3000 +500   3500   1200   400   2300   1900
//   3 carried deficit          3000 -700   2300   1200   400   1100    700
//   4 a bill already paid      3000    0   3000   1600     0   1400   1400
//   5 an overdue instalment    3000    0   3000   1200  1000   1800    800
//   6 a child's bill            3000    0   3000   1200   400   1800   1400
//   7 a skipped instalment      3000    0   3000   1200  1000   1800    800
//
// "Left" is the figure the Budgets card prints today: the allowance minus what
// was spent. "Spendable" is what the pacing already believes - the same figure
// with the bills still to come taken out of it. The card and the pacing sit on
// the same card, so a case where they disagree is the fault this table exists to
// name.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

AppProvider _app({
  required List<AppCategory> categories,
  required List<Budget> budgets,
  required List<AppTransaction> transactions,
  List<RecurringPayment> recurring = const [],
}) {
  final app = AppProvider();
  app.settings.currency = 'USD';
  app.categories = categories;
  app.accounts = [
    Account(
      id: 'acc1',
      name: 'Main Bank',
      type: 'bank',
      balance: 20000,
      currency: 'USD',
      colorValue: 0xFF1E88E5,
    ),
  ];
  app.budgets = budgets;
  app.transactions = transactions;
  app.recurring = recurring;
  return app;
}

AppCategory _cat(String id, String name, {String? parentId}) => AppCategory(
      id: id,
      name: name,
      type: 'expense',
      colorValue: 0xFF1E88E5,
      parentId: parentId,
    );

AppTransaction _spend(String id, double amount, DateTime date,
        {String categoryId = 'cat_car'}) =>
    AppTransaction(
      id: id,
      type: 'expense',
      amount: amount,
      description: 'Spend $id',
      accountId: 'acc1',
      categoryId: categoryId,
      date: date,
      currency: 'USD',
    );

RecurringPayment _bill({
  required String id,
  required double amount,
  required DateTime next,
  String categoryId = 'cat_car',
  String recurringType = 'subscription',
}) =>
    RecurringPayment(
      id: id,
      name: 'Bill $id',
      accountId: 'acc1',
      categoryId: categoryId,
      amount: amount,
      freqVal: 1,
      freqUnit: 'months',
      startDate: next,
      nextDate: next,
      recurringType: recurringType,
    );

/// The figures read from one function - `budgetPacing` - which is what the
/// pacing, the card and the Home tile all read. "Left" is the figure the card
/// used to print on its own; "spendable" is what it prints now.
class _Row {
  _Row(this.app, this.budget, this.now)
      : pacing = app.budgetPacing(budget, now);

  final AppProvider app;
  final Budget budget;
  final DateTime now;
  final BudgetPacingInfo pacing;

  double get base => budget.amount;
  double get rollover => app.budgetRollover(budget, now);
  double get effective => pacing.allowance;
  double get spent => pacing.spent;
  double get due => pacing.committed;
  double get overdue => app.recurringOverdue(today: now, categoryId: budget.categoryId);
  double get left => effective - spent;
  double get spendable => pacing.spendable;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  final now = DateTime(2026, 9, 10);
  final periodStart = DateTime(2026, 9, 1);

  test('case 1 - a plain month sets the bills still due aside', () {
    final budget = Budget(
      id: 'b1',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: periodStart,
    );
    final row = _Row(
      _app(
        categories: [_cat('cat_car', 'Car')],
        budgets: [budget],
        transactions: [_spend('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          _bill(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
        ],
      ),
      budget,
      now,
    );

    expect(row.base, 3000);
    expect(row.rollover, 0);
    expect(row.effective, 3000);
    expect(row.spent, 1200);
    expect(row.due, 400);
    expect(row.left, 1800);
    expect(row.spendable, 1400);
  });

  test('case 2 - a carried surplus raises the allowance', () {
    final budget = Budget(
      id: 'b2',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: DateTime(2026, 8, 1),
      allowRollover: true,
    );
    final row = _Row(
      _app(
        categories: [_cat('cat_car', 'Car')],
        budgets: [budget],
        transactions: [
          _spend('t1', 2500, DateTime(2026, 8, 12)),
          _spend('t2', 1200, DateTime(2026, 9, 4)),
        ],
        recurring: [
          _bill(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
        ],
      ),
      budget,
      now,
    );

    expect(row.rollover, 500);
    expect(row.effective, 3500);
    expect(row.spent, 1200);
    expect(row.left, 2300);
    expect(row.spendable, 1900);
  });

  test('case 3 - a carried deficit lowers it, and never below zero', () {
    final budget = Budget(
      id: 'b3',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: DateTime(2026, 8, 1),
      allowRollover: true,
    );
    final row = _Row(
      _app(
        categories: [_cat('cat_car', 'Car')],
        budgets: [budget],
        transactions: [
          _spend('t1', 3700, DateTime(2026, 8, 12)),
          _spend('t2', 1200, DateTime(2026, 9, 4)),
        ],
        recurring: [
          _bill(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
        ],
      ),
      budget,
      now,
    );

    expect(row.rollover, -700);
    expect(row.effective, 2300);
    expect(row.spent, 1200);
    expect(row.left, 1100);
    expect(row.spendable, 700);
  });

  test('case 4 - a bill already paid is spent, not still due', () {
    final budget = Budget(
      id: 'b4',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: periodStart,
    );
    final row = _Row(
      _app(
        categories: [_cat('cat_car', 'Car')],
        budgets: [budget],
        transactions: [
          _spend('t1', 1200, DateTime(2026, 9, 4)),
          // The bill that fell on the 2nd, paid on the 2nd.
          _spend('t2', 400, DateTime(2026, 9, 2)),
        ],
        recurring: [
          // Paid, so its next date moved on to October: nothing is overdue and
          // nothing of it is still to come this month.
          _bill(id: 'r1', amount: 400, next: DateTime(2026, 10, 2)),
        ],
      ),
      budget,
      now,
    );

    expect(row.overdue, 0);
    expect(row.due, 0);
    expect(row.spent, 1600);
    expect(row.left, 1400);
    expect(row.spendable, 1400);
  });

  test('case 5 - an instalment that fell due unpaid is overdue and still owed', () {
    final budget = Budget(
      id: 'b5',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: periodStart,
    );
    final row = _Row(
      _app(
        categories: [_cat('cat_car', 'Car')],
        budgets: [budget],
        transactions: [_spend('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          // The instalment fell due on the 5th and was not paid. It is still
          // money owed this month, so it is still money the allowance cannot
          // hand him.
          _bill(
              id: 'r_skip',
              amount: 600,
              next: DateTime(2026, 9, 5),
              recurringType: 'installment'),
          _bill(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
        ],
      ),
      budget,
      now,
    );

    expect(row.left, 1800);
    // The instalment fell due unanswered, so it is overdue and still owed; the
    // 400 bill is still to come. Both are money the allowance cannot hand him.
    expect(row.overdue, 600);
    expect(row.due, 1000);
    expect(row.spendable, 800);
  });

  test("case 6 - a budget carries its subcategory's bill", () {
    final budget = Budget(
      id: 'b6',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: periodStart,
    );
    final row = _Row(
      _app(
        categories: [
          _cat('cat_car', 'Car'),
          _cat('cat_fuel', 'Fuel', parentId: 'cat_car'),
        ],
        budgets: [budget],
        transactions: [_spend('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          // Filed on the child, counted by the parent's budget.
          _bill(
              id: 'r1',
              amount: 400,
              next: DateTime(2026, 9, 20),
              categoryId: 'cat_fuel'),
        ],
      ),
      budget,
      now,
    );

    expect(row.due, 400);
    expect(row.left, 1800);
    expect(row.spendable, 1400);
  });

  test('case 7 - an instalment that was skipped has moved, and is not overdue', () {
    final budget = Budget(
      id: 'b7',
      categoryId: 'cat_car',
      amount: 3000,
      period: 'monthly',
      createdAt: periodStart,
    );
    final row = _Row(
      _app(
        categories: [_cat('cat_car', 'Car')],
        budgets: [budget],
        transactions: [_spend('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          // Skipped on the 5th, so its date moved to the 25th. Nothing is
          // overdue; the money is still this month's, counted once, forward.
          _bill(
              id: 'r_skip',
              amount: 600,
              next: DateTime(2026, 9, 25),
              recurringType: 'installment'),
          _bill(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
        ],
      ),
      budget,
      now,
    );

    expect(row.overdue, 0);
    expect(row.due, 1000);
    expect(row.spendable, 800);
  });
}
