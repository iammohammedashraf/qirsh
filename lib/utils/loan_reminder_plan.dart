// lib/utils/loan_reminder_plan.dart
//
// When a loan's payment reminder speaks, on the same rule the جمعية planner
// follows: the moment never lands in the past, and a payment whose day has gone
// by speaks now and says it is late instead of slipping to next month.
//
// Pure: the caller supplies "now".
import '../models/models.dart';
import '../services/date_scheduling.dart';

class LoanReminderPlan {
  const LoanReminderPlan({
    required this.dueMoment,
    required this.dueDate,
    required this.overdue,
  });

  /// The moment the notification is set for. Never in the past.
  final DateTime dueMoment;

  /// The payment's own day, at midnight.
  final DateTime dueDate;

  /// The day has gone by and the payment is still unpaid.
  final bool overdue;
}

/// The plan for [l], or null when the loan is settled or its reminder is off.
LoanReminderPlan? loanReminderPlan(Loan l, DateTime now) {
  if (!l.reminderEnabled || l.isSettled) return null;

  final parts = l.reminderTime.split(':');
  final hour = int.tryParse(parts.isEmpty ? '' : parts[0]) ?? 9;
  final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

  final first = l.firstInstalmentMonth;
  final thisMonth = DateTime(now.year, now.month, 1);
  final firstMonth = DateTime(first.year, first.month, 1);
  // A loan entered on the 24th with the default day of 1 cannot have been due
  // on the 1st, so the first thing it says is its first instalment, not a
  // payment it is already behind on.
  if (thisMonth.isBefore(firstMonth)) {
    final firstMoment = clampedMonthlyDate(first.year, first.month, l.reminderDay);
    final moment =
        DateTime(firstMoment.year, firstMoment.month, firstMoment.day, hour, minute);
    return LoanReminderPlan(
      dueMoment: nextSpeakMoment(moment, hour, minute, now),
      dueDate: DateTime(firstMoment.year, firstMoment.month, firstMoment.day),
      overdue: false,
    );
  }

  final dueDay = clampedMonthlyDate(now.year, now.month, l.reminderDay);
  final dueDate = DateTime(dueDay.year, dueDay.month, dueDay.day);
  final dueMoment = DateTime(dueDate.year, dueDate.month, dueDate.day, hour, minute);
  final today = DateTime(now.year, now.month, now.day);

  return LoanReminderPlan(
    dueMoment: nextSpeakMoment(dueMoment, hour, minute, now),
    dueDate: dueDate,
    overdue: dueDate.isBefore(today),
  );
}
