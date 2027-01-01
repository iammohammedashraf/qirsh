// test/instalment_reminder_wiring_test.dart
//
// A plan is a RecurringPayment row, so the subscription scheduler used to carry
// it. It carries it no longer: one family, one scheduler, one notice per
// payment. These guards read the source and refuse a return to two.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final provider = File('lib/providers/app_provider.dart').readAsStringSync();
  final notifications =
      File('lib/services/notification_service.dart').readAsStringSync();
  final settings = File('lib/screens/settings_screen.dart').readAsStringSync();

  test('the boot pass arms instalment plans', () {
    final start = provider.indexOf('Future<void> load(');
    final boot = provider.substring(
        start, provider.indexOf('startAutoPayTimer();', start));
    expect(boot, contains('rescheduleAllPlans('));
  });

  test('every pass that re-arms the subscriptions re-arms the plans', () {
    expect(provider, contains('_rescheduleRecurringReminders();'));
    final helper = provider.substring(
        provider.indexOf('Future<void> _rescheduleRecurringReminders()'));
    expect(helper.substring(0, 400), contains('rescheduleAllPlans('));
  });

  test('the subscription scheduler arms no plan', () {
    expect(notifications, contains('if (r.isInstallment) return;'));
    expect(notifications, contains('if (r.isInstallment) continue;'));
  });

  test('the provider arms a recurring row through one door', () {
    // One call site: inside the helper. A second one would be a path that can
    // announce a plan as a subscription.
    expect('_notif.scheduleReminder('.allMatches(provider).length, 1);
  });

  test('the family has its own switch in settings', () {
    expect(settings, contains("settingKey: 'remindersInstalments'"));
  });
}
