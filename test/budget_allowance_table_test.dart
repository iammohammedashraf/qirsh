// The allowance table: what a budget's allowance is made of, case by case.
//
// Written before the function, from the shapes the budget feature itself
// produces. Each case states base, rollover, effective, spent, bills still to
// come or already overdue, what is left, and what is genuinely spendable.
//
//   case                       base  roll  eff   spent  due   left   spendable
//   1 plain month              3000    0   3000   1200   400   1800   1400
//   2 carried surplus          3000 +500   3500   1200   400   2300   1900
//   3 carried deficit          3000 -700   2300   1200   400   1100    700
//   4 a bill already paid      3000    0   3000   1600     0   1400   1400
//
// Cases 5 to 7 - an overdue instalment, a child's bill, and a skipped
// instalment - are in budget_allowance_overdue_test.dart.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

import 'support/allowance_table.dart';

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
    final row = AllowanceRow(
      seedAllowanceApp(
        categories: [catOf('cat_car', 'Car')],
        budgets: [budget],
        transactions: [spendOf('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          billOf(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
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
    final row = AllowanceRow(
      seedAllowanceApp(
        categories: [catOf('cat_car', 'Car')],
        budgets: [budget],
        transactions: [
          spendOf('t1', 2500, DateTime(2026, 8, 12)),
          spendOf('t2', 1200, DateTime(2026, 9, 4)),
        ],
        recurring: [
          billOf(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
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
    final row = AllowanceRow(
      seedAllowanceApp(
        categories: [catOf('cat_car', 'Car')],
        budgets: [budget],
        transactions: [
          spendOf('t1', 3700, DateTime(2026, 8, 12)),
          spendOf('t2', 1200, DateTime(2026, 9, 4)),
        ],
        recurring: [
          billOf(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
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
    final row = AllowanceRow(
      seedAllowanceApp(
        categories: [catOf('cat_car', 'Car')],
        budgets: [budget],
        transactions: [
          spendOf('t1', 1200, DateTime(2026, 9, 4)),
          // The bill that fell on the 2nd, paid on the 2nd.
          spendOf('t2', 400, DateTime(2026, 9, 2)),
        ],
        recurring: [
          // Paid, so its next date moved on to October: nothing is overdue and
          // nothing of it is still to come this month.
          billOf(id: 'r1', amount: 400, next: DateTime(2026, 10, 2)),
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
}
