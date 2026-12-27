// The fixtures behind the allowance table: one app, one budget, one row of
// figures read from `budgetPacing` - the single function the pacing, the card
// and anything else that asks what is his to spend all read.
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

AppProvider seedAllowanceApp({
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

AppCategory catOf(String id, String name, {String? parentId}) => AppCategory(
      id: id,
      name: name,
      type: 'expense',
      colorValue: 0xFF1E88E5,
      parentId: parentId,
    );

AppTransaction spendOf(String id, double amount, DateTime date,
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

RecurringPayment billOf({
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
class AllowanceRow {
  AllowanceRow(this.app, this.budget, this.now)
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

