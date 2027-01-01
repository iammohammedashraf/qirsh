// lib/utils/gam3ya_reminder_plan.dart
//
// When a جمعية circle's next contribution reminder should speak, worked out
// from the circle, the periods already decided, and a "now" the caller
// supplies. Nothing here reads the clock: the caller passes it, so a test can
// ask about any day without pinning anything.
import '../models/models.dart';

/// One contribution period's reminder: which period, when it is due, the
/// moment the notification is set for, and whether it is already late.
class Gam3yaReminderPlan {
  const Gam3yaReminderPlan({
    required this.periodIndex,
    required this.dueDate,
    required this.speakAt,
    required this.overdue,
  });

  /// 0-based contribution period this reminder is about.
  final int periodIndex;

  /// The period's due date, at midnight.
  final DateTime dueDate;

  /// The moment the notification is set for. Never in the past: a period
  /// whose reminder time has already gone by speaks at the next minute
  /// instead of being skipped to the following period.
  final DateTime speakAt;

  /// The due date has gone by. The reminder still speaks - a contribution he
  /// still owes is exactly the one worth telling him about - it just says so.
  final bool overdue;
}

/// The first contribution period with no recorded decision, in due order.
/// Pre-tracking periods ([Gam3ya.monthsPaid]) are already settled, and a
/// recorded payment or an explicit skip settles a period too.
int? gam3yaFirstUndecidedIndex(Gam3ya g, Set<int> decided) {
  for (var i = g.monthsPaid; i < g.durationMonths; i++) {
    if (!decided.contains(i)) return i;
  }
  return null;
}

/// The reminder for [g], or null when every period is settled.
///
/// [now] is the caller's clock. A circle whose switch is off has no plan; the
/// caller checks that before asking.
Gam3yaReminderPlan? gam3yaReminderPlan(
  Gam3ya g,
  Set<int> decided,
  DateTime now,
) {
  final index = gam3yaFirstUndecidedIndex(g, decided);
  if (index == null) return null;

  final parts = g.reminderTime.split(':');
  final hour = int.tryParse(parts.isEmpty ? '' : parts[0]) ?? 9;
  final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

  final dueDate = g.dueDateForMonth(index);
  final dueMoment = DateTime(dueDate.year, dueDate.month, dueDate.day, hour, minute);

  // The next minute, on the minute: a moment the notification plugin will
  // always accept, even when the reminder's own time has already gone by.
  final earliest = DateTime(now.year, now.month, now.day, now.hour, now.minute)
      .add(const Duration(minutes: 1));
  final speakAt = dueMoment.isAfter(earliest) ? dueMoment : earliest;

  final today = DateTime(now.year, now.month, now.day);
  final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
  final overdue = dueDay.isBefore(today);

  return Gam3yaReminderPlan(
    periodIndex: index,
    dueDate: dueDay,
    speakAt: speakAt,
    overdue: overdue,
  );
}
