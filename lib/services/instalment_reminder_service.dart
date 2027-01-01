// lib/services/instalment_reminder_service.dart
//
// Instalment plan reminders: their own family, channel and id space, on the
// loans pattern.
//
// A plan is a RecurringPayment row, so the subscription scheduler used to carry
// it. It does not any more - a plan is armed here and only here, so he is never
// told twice about the same payment.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/instalment_reminder_plan.dart';
import '../utils/service_localizations.dart';
import 'date_scheduling.dart';
import 'reminder_switches.dart';

class InstalmentReminderService {
  static final InstalmentReminderService _instance =
      InstalmentReminderService._();
  factory InstalmentReminderService() => _instance;
  InstalmentReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'expensy_instalments';
  static const _channelName = 'Instalment Plan Reminders';
  static const _channelDesc = 'Reminders when an instalment plan payment is due';

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      const androidSettings =
          AndroidInitializationSettings('ic_notification');
      await _plugin.initialize(
          settings: const InitializationSettings(android: androidSettings));
      _initialized = true;

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDesc,
        importance: Importance.high,
      ));
    } catch (e) {
      debugPrint('InstalmentReminderService initialize warning: $e');
    }
  }

  Future<void> _ensureInit() async {
    if (!_initialized) await initialize();
  }

  Future<bool> hasPermission() async {
    await _ensureInit();
    if (!_initialized) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return (await android?.areNotificationsEnabled()) ?? false;
  }

  // 4,000,000 and 4,400,000 are the only two partitions nothing else uses.
  int _notifId(String planId) {
    var hash = 0;
    for (var i = 0; i < planId.length; i++) {
      hash = 31 * hash + planId.codeUnitAt(i);
    }
    return 4000000 + ((hash & 0x0FFFFFFF) % 400000);
  }

  int _advanceId(String planId) {
    var hash = 0;
    for (var i = 0; i < planId.length; i++) {
      hash = 31 * hash + planId.codeUnitAt(i);
    }
    return 4400000 + ((hash & 0x0FFFFFFF) % 400000);
  }

  NotificationDetails _buildDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
  }

  /// Arm [r]'s due-day notice, and its advance notice when the plan asks for
  /// one. A family switch that is off cancels instead of arming, so turning the
  /// family off clears what it had already set.
  Future<void> schedulePlan(
    RecurringPayment r, {
    required int leadDays,
    required DateTime now,
    required String mainCurrency,
  }) async {
    if (!ReminderSwitches.instalments) {
      await cancelPlan(r.id);
      return;
    }
    if (!r.reminderEnabled) {
      await cancelPlan(r.id);
      return;
    }
    final plan = instalmentReminderPlan(r, now, leadDays: leadDays);
    if (plan == null) {
      await cancelPlan(r.id);
      return;
    }
    await _ensureInit();
    if (!_initialized) return;
    if (!(await hasPermission())) return;

    final loc = ServiceLocalizations.current;
    final amount = formatAmount(r.amount, mainCurrency);

    try {
      await _plugin.zonedSchedule(
        id: _notifId(r.id),
        title: loc.notif_instalmentDueTitle,
        body: plan.overdue
            ? loc.notif_instalmentOverdueBody(r.name, amount)
            : loc.notif_instalmentDueBody(r.name, amount),
        scheduledDate: toUtcTz(plan.dueMoment),
        notificationDetails: _buildDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: r.id,
      );
      final advance = plan.advanceMoment;
      if (advance != null) {
        await _plugin.zonedSchedule(
          id: _advanceId(r.id),
          title: loc.notif_instalmentDueSoonTitle,
          body: loc.notif_instalmentDueSoonBody(r.name, amount),
          scheduledDate: toUtcTz(advance),
          notificationDetails: _buildDetails(),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: r.id,
        );
      }
    } catch (e) {
      debugPrint('InstalmentReminderService schedulePlan warning: $e');
    }
  }

  /// Cancel both notices for [planId]. Safe on an id that was never armed.
  Future<void> cancelPlan(String planId) async {
    try {
      await _ensureInit();
      if (!_initialized) return;
      await _plugin.cancel(id: _notifId(planId));
      await _plugin.cancel(id: _advanceId(planId));
    } catch (e) {
      debugPrint('InstalmentReminderService cancelPlan warning: $e');
    }
  }

  /// Cancel every plan's notices, then arm the ones that should speak. Used at
  /// boot and after a restore.
  Future<void> rescheduleAllPlans(
    List<RecurringPayment> plans, {
    required int leadDays,
    required DateTime now,
    required String mainCurrency,
  }) async {
    try {
      await _ensureInit();
      for (final r in plans) {
        await cancelPlan(r.id);
      }
      for (final r in plans) {
        if (!r.reminderEnabled) continue;
        await schedulePlan(r,
            leadDays: leadDays, now: now, mainCurrency: mainCurrency);
      }
    } catch (e) {
      debugPrint('InstalmentReminderService rescheduleAllPlans warning: $e');
    }
  }
}
