// lib/utils/instalment_reminder_plan.dart
//
// What an instalment plan's reminder should do the next time the app arms it.
// Pure: the caller supplies "now", so a test can ask about any day and nothing
// here reads a clock.
import '../models/models.dart';
import '../services/date_scheduling.dart';

/// One plan's reminder: the moment the due-day notice is set for, the moment
/// its advance notice is set for (null when the plan does not ask for one, or
/// when it would land after the due-day notice), and whether the payment is
/// already late.
class InstalmentReminderPlan {
  const InstalmentReminderPlan({
    required this.dueMoment,
    required this.advanceMoment,
    required this.overdue,
  });

  final DateTime dueMoment;
  final DateTime? advanceMoment;
  final bool overdue;
}

/// The plan for [r], or null when the plan owes nothing more.
///
/// [leadDays] is the shared advance-notice lead: the same number every family
/// with a date uses, so the setting stays one answer rather than one per plan.
InstalmentReminderPlan? instalmentReminderPlan(
  RecurringPayment r,
  DateTime now, {
  required int leadDays,
}) {
  if (!r.isInstallment) return null;
  // Nothing left to bill: the plan's last payment is behind us.
  if (r.isInstallmentEnded) return null;

  final parts = r.reminderTime.split(':');
  final hour = int.tryParse(parts.isEmpty ? '' : parts[0]) ?? 9;
  final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

  final dueMoment = nextSpeakMoment(r.nextDate, hour, minute, now);

  DateTime? advanceMoment;
  if (r.earlyReminderEnabled && leadDays > 0) {
    final advanceDay = r.nextDate.subtract(Duration(days: leadDays));
    final candidate = nextSpeakMoment(advanceDay, hour, minute, now);
    // A payment already late has one thing to say, not two: the advance
    // notice would only repeat the due-day notice at the same minute.
    if (candidate.isBefore(dueMoment)) advanceMoment = candidate;
  }

  final today = DateTime(now.year, now.month, now.day);
  final dueDay = DateTime(r.nextDate.year, r.nextDate.month, r.nextDate.day);

  return InstalmentReminderPlan(
    dueMoment: dueMoment,
    advanceMoment: advanceMoment,
    overdue: dueDay.isBefore(today),
  );
}
