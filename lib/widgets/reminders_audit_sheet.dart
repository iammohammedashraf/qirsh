// lib/widgets/reminders_audit_sheet.dart
//
// The one place that answers "what will actually reach me". He reported missing
// notifications, and the failure was a switch that looked on while nothing armed
// it, so this sheet does not repeat the switches back at him: every line is
// built from the audit, which is built from what each scheduler reads.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/app_provider.dart';
import '../theme/ember.dart';
import '../widgets/motion.dart';
import '../utils/numerals.dart';
import '../utils/reminder_audit.dart';
import 'shared_widgets.dart';

/// Builds the audit from the provider's own lists and the settings the
/// schedulers read - never from a second copy of them.
ReminderAudit reminderAuditFor(AppProvider app) {
  final s = app.settings;
  return buildReminderAudit(ReminderAuditInput(
    now: app.nowForReminders,
    leadDays: s.reminderLeadDays,
    cardsOn: s.remindersCards,
    loansOn: s.remindersLoans,
    certificatesOn: s.remindersCertificates,
    recurringOn: s.remindersRecurring,
    lendedOn: s.remindersLended,
    instalmentsOn: s.remindersInstalments,
    // A circle carries its own switch; there is no family switch above it.
    gam3yaOn: true,
    dailyOn: s.dailyReminderEnabled,
    dailyTime: s.dailyReminderTime,
    budgetAlertsOn: s.budgetAlertsEnabled,
    accounts: app.accounts,
    loanList: app.loans,
    certificateList: app.certificates,
    lendedList: app.lended,
    recurringList: app.recurring,
    gam3yaList: app.gam3yas,
    decidedIndicesOf: app.gam3yaDecidedIndicesFor,
  ));
}

Future<void> showRemindersAuditSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    sheetAnimationStyle: kSheetMotion,
    context: context,
    isScrollControlled: true,
    backgroundColor: Ember.surface,
    barrierColor: const Color(0xCC000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: Ember.lineStrong),
    ),
    builder: (_) => const RemindersAuditSheet(),
  );
}

class RemindersAuditSheet extends StatelessWidget {
  const RemindersAuditSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final app = context.watch<AppProvider>();
    final audit = reminderAuditFor(app);
    final cs = Theme.of(context).colorScheme;

    String familyName(String key) {
      switch (key) {
        case 'cards':
          return l10n.settings_remindersCards;
        case 'loans':
          return l10n.settings_remindersLoans;
        case 'certificates':
          return l10n.settings_remindersCertificates;
        case 'recurring':
          return l10n.settings_remindersRecurring;
        case 'lended':
          return l10n.settings_remindersLended;
        case 'instalments':
          return l10n.settings_remindersInstalments;
        case 'daily':
          return l10n.settings_dailyReminder;
        case 'budget':
          return l10n.settings_budgetAlerts;
      }
      return key;
    }

    String stateLine(ReminderAuditRow row) {
      switch (row.state) {
        case ReminderArmedState.armed:
          final when = row.nextAt == null
              ? ''
              : AppDate('d MMM yyyy').format(row.nextAt!);
          return l10n.reminders_auditNext(when);
        case ReminderArmedState.nothingToRemind:
          return l10n.reminders_auditNothing;
        case ReminderArmedState.onEvent:
          return l10n.reminders_auditOnEvent;
        case ReminderArmedState.off:
          return row.itemCount > 0
              ? l10n.reminders_auditOffWith(Numerals.count(row.itemCount))
              : l10n.reminders_auditOff;
      }
    }

    return SheetShell(
      showHandle: true,
      title: l10n.reminders_auditTitle,
      subtitle: l10n.reminders_auditSubtitle,
      children: [
        for (final row in audit.families)
          _AuditRow(
            name: familyName(row.key),
            detail: stateLine(row),
            state: row.state,
            cs: cs,
          ),
        if (audit.circles.isNotEmpty) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 4),
            child: Text(
              l10n.reminders_auditCircles,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: cs.onSurfaceVariant,
                letterSpacing: 0.4,
              ),
            ),
          ),
          for (final row in audit.circles)
            _AuditRow(
              name: row.circleName ?? '',
              detail: stateLine(row),
              state: row.state,
              cs: cs,
            ),
        ],
      ],
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({
    required this.name,
    required this.detail,
    required this.state,
    required this.cs,
  });

  final String name;
  final String detail;
  final ReminderArmedState state;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final lit = state == ReminderArmedState.armed ||
        state == ReminderArmedState.onEvent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            lit ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
            size: 18,
            color: lit ? cs.primary : cs.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(detail,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
