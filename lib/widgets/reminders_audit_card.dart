// lib/widgets/reminders_audit_card.dart
//
// The one-time answer, on the first open after the update: which reminders are
// off. He reported missing notifications, so the answer arrives on the screen he
// already opens rather than waiting to be found in Settings - and it is built
// from the same audit the sheet reads, so it cannot drift from what the
// schedulers will actually do.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/app_provider.dart';
import '../theme/ember.dart';
import '../utils/numerals.dart';
import '../utils/reminder_audit.dart';
import 'reminders_audit_sheet.dart';
import 'motion.dart';

/// The card, or nothing when every reminder is already on and armed - there is
/// nothing to tell him in that case.
class RemindersAuditCard extends StatelessWidget {
  const RemindersAuditCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    if (app.settings.remindersAuditSeen) return const SizedBox.shrink();
    final audit = reminderAuditFor(app);
    // The families that remind him about money, and his circles. The daily
    // nudge and budget alerts are quiet by his own choice and are not what this
    // round is about, so they do not put a card on his screen.
    const moneyFamilies = {
      'cards',
      'loans',
      'certificates',
      'recurring',
      'lended',
      'instalments',
    };
    final counted = audit.families
        .where((f) => moneyFamilies.contains(f.key))
        .toList();
    final off = [
      ...counted.where((f) => f.state == ReminderArmedState.off),
      ...audit.circles.where((c) => c.state == ReminderArmedState.off),
    ];
    if (off.isEmpty) return const SizedBox.shrink();

    final total = counted.length + audit.circles.length;
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    return PressLift(
      borderRadius: BorderRadius.circular(18),
      child: Material(
        color: Ember.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            app.updateSetting('remindersAuditSeen', true);
            showRemindersAuditSheet(context);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                Icon(Icons.notifications_off_outlined, size: 20, color: cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.reminders_auditTitle,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(
                        l10n.reminders_auditCardBody(
                            Numerals.count(off.length), Numerals.count(total)),
                        style: TextStyle(
                            fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.reminders_auditDismiss,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () =>
                      app.updateSetting('remindersAuditSeen', true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
