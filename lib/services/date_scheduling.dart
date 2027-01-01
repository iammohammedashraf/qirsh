// lib/services/date_scheduling.dart
// note: Shared date-clamping and next-monthly-reminder scheduling utilities for notification services.

import 'package:timezone/timezone.dart' as tz;

/// Returns a [DateTime] for [year]-[month]-[day], clamping [day] to the actual
/// number of days in that month (e.g., Feb 28/29, Apr 30).
DateTime clampedMonthlyDate(int year, int month, int day) {
  final maxDays = DateTime(year, month + 1, 0).day;
  final safeDay = day.clamp(1, maxDays);
  return DateTime(year, month, safeDay);
}

/// The moment a one-off reminder for [due] at [hour]:[minute] should be set
/// for, given [now].
///
/// Never in the past: a date that has already gone by speaks at the next
/// minute, so a payment he is late on still gets a word rather than a schedule
/// the platform cannot place.
DateTime nextSpeakMoment(DateTime due, int hour, int minute, DateTime now) {
  final dueMoment = DateTime(due.year, due.month, due.day, hour, minute);
  final earliest = DateTime(now.year, now.month, now.day, now.hour, now.minute)
      .add(const Duration(minutes: 1));
  return dueMoment.isAfter(earliest) ? dueMoment : earliest;
}

/// The next monthly moment at [hour]:[minute], [daysBefore] days ahead of
/// [dueDay], from [now] - the same arithmetic [nextMonthlyReminderTzDate] does,
/// returned as a plain local [DateTime] so an audit can state it.
DateTime nextMonthlyMoment({
  required int dueDay,
  required int daysBefore,
  required int hour,
  required int minute,
  required DateTime now,
}) {
  var year = now.year;
  var month = now.month;
  while (true) {
    final day = clampedMonthlyDate(year, month, dueDay)
        .subtract(Duration(days: daysBefore));
    final moment = DateTime(day.year, day.month, day.day, hour, minute);
    if (!moment.isBefore(now)) return moment;
    month++;
    if (month > 12) {
      month = 1;
      year++;
    }
  }
}

/// The local wall-clock moment as the UTC instant the plugin schedules on.
tz.TZDateTime toUtcTz(DateTime local) {
  final utc = local.subtract(local.timeZoneOffset);
  return tz.TZDateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute);
}

/// Computes the next future [tz.TZDateTime] instance in UTC for a monthly
/// reminder occurring [daysBefore] the [dueDay] of the month at [hour]:[minute].
tz.TZDateTime? nextMonthlyReminderTzDate({
  required int dueDay,
  required int daysBefore,
  required int hour,
  required int minute,
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();
  var targetDate = clampedMonthlyDate(now.year, now.month, dueDay);
  targetDate = targetDate.subtract(Duration(days: daysBefore));
  targetDate =
      DateTime(targetDate.year, targetDate.month, targetDate.day, hour, minute);

  var currentMonth = now.month;
  var currentYear = now.year;
  while (targetDate.isBefore(now)) {
    currentMonth++;
    if (currentMonth > 12) {
      currentMonth = 1;
      currentYear++;
    }
    targetDate = clampedMonthlyDate(currentYear, currentMonth, dueDay);
    targetDate = targetDate.subtract(Duration(days: daysBefore));
    targetDate = DateTime(
        targetDate.year, targetDate.month, targetDate.day, hour, minute);
  }

  final offset = targetDate.timeZoneOffset;
  final utc = targetDate.subtract(offset);
  final tzDate =
      tz.TZDateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute);

  if (tzDate.isBefore(tz.TZDateTime.now(tz.UTC))) return null;
  return tzDate;
}
