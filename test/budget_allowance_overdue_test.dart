// The allowance table, continued: an overdue instalment, a budget carrying its
// subcategory's bill, and a skipped instalment whose date moved.
//
//   case                       base  roll  eff   spent  due   left   spendable
//   5 an overdue instalment    3000    0   3000   1200  1000   1800    800
//   6 a child's bill            3000    0   3000   1200   400   1800   1400
//   7 a skipped instalment      3000    0   3000   1200  1000   1800    800
//
// Case 5 and case 7 reach the same figures by different roads: in 5 the
// instalment fell due unanswered and is overdue; in 7 it was skipped, so its
// date moved and nothing is overdue. The difference is the state in the record,
// not the calendar.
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

  test('case 5 - an instalment that fell due unpaid is overdue and still owed', () {
    final budget = Budget(
      id: 'b5',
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
          // The instalment fell due on the 5th and was not paid. It is still
          // money owed this month, so it is still money the allowance cannot
          // hand him.
          billOf(
              id: 'r_skip',
              amount: 600,
              next: DateTime(2026, 9, 5),
              recurringType: 'installment'),
          billOf(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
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
    final row = AllowanceRow(
      seedAllowanceApp(
        categories: [
          catOf('cat_car', 'Car'),
          catOf('cat_fuel', 'Fuel', parentId: 'cat_car'),
        ],
        budgets: [budget],
        transactions: [spendOf('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          // Filed on the child, counted by the parent's budget.
          billOf(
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
    final row = AllowanceRow(
      seedAllowanceApp(
        categories: [catOf('cat_car', 'Car')],
        budgets: [budget],
        transactions: [spendOf('t1', 1200, DateTime(2026, 9, 4))],
        recurring: [
          // Skipped on the 5th, so its date moved to the 25th. Nothing is
          // overdue; the money is still this month's, counted once, forward.
          billOf(
              id: 'r_skip',
              amount: 600,
              next: DateTime(2026, 9, 25),
              recurringType: 'installment'),
          billOf(id: 'r1', amount: 400, next: DateTime(2026, 9, 20)),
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
