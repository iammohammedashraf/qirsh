// lib/utils/reminder_audit.dart
//
// What the app would actually say, family by family: the switch as the
// schedulers read it, how many things that family could speak about, and when
// it next speaks.
//
// This is not a hand-kept list of families. Each row is computed from the same
// items and the same arithmetic its scheduler uses, so a family whose switch is
// on while nothing is armed reads as "nothing to remind", not as "on" - which
// is the failure that started this round.
import '../models/models.dart';
import '../services/date_scheduling.dart';
import 'gam3ya_reminder_plan.dart';
import 'instalment_reminder_plan.dart';

/// Whether a family will speak, and why not when it will not.
enum ReminderArmedState {
  /// Something is scheduled: [ReminderAuditRow.nextAt] says when.
  armed,

  /// The switch is on but nothing would be said - no card with a bill, no
  /// loan, no plan, every contribution settled.
  nothingToRemind,

  /// The switch is off, so nothing is armed whatever exists.
  off,

  /// Not a schedule at all: the family speaks when something happens (budget
  /// alerts cross a limit; there is no next moment to state).
  onEvent,
}

/// One line of the audit: a family, or a جمعية circle.
class ReminderAuditRow {
  const ReminderAuditRow({
    required this.key,
    required this.state,
    required this.itemCount,
    this.circleName,
    this.nextAt,
  });

  /// Stable key: the family name, or `gam3ya:<id>` for a circle.
  final String key;

  /// Set only on a circle's row, which is listed by its own name.
  final String? circleName;

  final ReminderArmedState state;

  /// How many items the family would speak about if the switch is on.
  final int itemCount;

  /// The next moment it speaks, when [state] is [ReminderArmedState.armed].
  final DateTime? nextAt;
}

class ReminderAudit {
  const ReminderAudit({required this.families, required this.circles});

  final List<ReminderAuditRow> families;
  final List<ReminderAuditRow> circles;

  bool get anythingOff =>
      families.any((f) => f.state == ReminderArmedState.off) ||
      circles.any((c) => c.state == ReminderArmedState.off);
}

/// Everything the audit needs, so the builder stays free of the provider and a
/// test can state one family at a time.
class ReminderAuditInput {
  const ReminderAuditInput({
    required this.now,
    required this.leadDays,
    this.cardsOn = true,
    this.loansOn = true,
    this.certificatesOn = true,
    this.recurringOn = true,
    this.lendedOn = true,
    this.instalmentsOn = true,
    this.gam3yaOn = true,
    this.dailyOn = false,
    this.dailyTime = '22:00',
    this.budgetAlertsOn = true,
    this.accounts = const [],
    this.loanList = const [],
    this.certificateList = const [],
    this.lendedList = const [],
    this.recurringList = const [],
    this.gam3yaList = const [],
    this.decidedIndicesOf = _noneDecided,
  });

  final DateTime now;
  final int leadDays;

  final bool cardsOn;
  final bool loansOn;
  final bool certificatesOn;
  final bool recurringOn;
  final bool lendedOn;
  final bool instalmentsOn;
  final bool gam3yaOn;
  final bool dailyOn;
  final String dailyTime;
  final bool budgetAlertsOn;

  final List<Account> accounts;
  final List<Loan> loanList;
  final List<Certificate> certificateList;
  final List<LendedMoney> lendedList;
  final List<RecurringPayment> recurringList;
  final List<Gam3ya> gam3yaList;
  final Set<int> Function(Gam3ya) decidedIndicesOf;

  static Set<int> _noneDecided(Gam3ya _) => const <int>{};
}

(int, int) _hourMinute(String time) {
  final parts = time.split(':');
  return (
    int.tryParse(parts.isEmpty ? '' : parts[0]) ?? 9,
    parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
  );
}

/// The audit for [input]. A family with no scheduler is not invented here: the
/// row is built from the items its own scheduler reads.
ReminderAudit buildReminderAudit(ReminderAuditInput input) {
  final now = input.now;

  ReminderAuditRow row(
    String key,
    bool on,
    List<DateTime> moments, {
    bool onEvent = false,
  }) {
    if (onEvent) {
      return ReminderAuditRow(
        key: key,
        state: on ? ReminderArmedState.onEvent : ReminderArmedState.off,
        itemCount: 0,
      );
    }
    if (!on) {
      return ReminderAuditRow(
        key: key,
        state: ReminderArmedState.off,
        itemCount: moments.length,
      );
    }
    if (moments.isEmpty) {
      return ReminderAuditRow(
        key: key,
        state: ReminderArmedState.nothingToRemind,
        itemCount: 0,
      );
    }
    moments.sort();
    return ReminderAuditRow(
      key: key,
      state: ReminderArmedState.armed,
      itemCount: moments.length,
      nextAt: moments.first,
    );
  }

  // Cards: a credit or paylater account that owes money and has a due day.
  final cardMoments = <DateTime>[];
  for (final a in input.accounts) {
    if (!a.isCreditLike || !a.creditReminderEnabled || a.dueDay == null) {
      continue;
    }
    if (a.balance >= 0) continue;
    final (h, m) = _hourMinute(a.creditReminderTime);
    cardMoments.add(nextMonthlyMoment(
        dueDay: a.dueDay!, daysBefore: 0, hour: h, minute: m, now: now));
  }

  // Loans: an unsettled loan with its switch on.
  final loanMoments = <DateTime>[];
  for (final l in input.loanList) {
    if (!l.reminderEnabled || l.isSettled) continue;
    final (h, m) = _hourMinute(l.reminderTime);
    loanMoments.add(nextMonthlyMoment(
        dueDay: l.reminderDay, daysBefore: 0, hour: h, minute: m, now: now));
  }

  // Certificates: an unsettled certificate's next payout.
  final certMoments = <DateTime>[];
  for (final c in input.certificateList) {
    if (!c.reminderEnabled || c.isSettled) continue;
    final next = c.nextCollectionDateAt(now);
    if (next == null) continue;
    final (h, m) = _hourMinute(c.reminderTime);
    certMoments.add(nextSpeakMoment(next, h, m, now));
  }

  // Money lent and borrowed: an unsettled row with a due date.
  final lendedMoments = <DateTime>[];
  for (final l in input.lendedList) {
    if (!l.reminderEnabled || l.isSettled || l.dueDate == null) continue;
    final (h, m) = _hourMinute(l.reminderTime);
    lendedMoments.add(nextSpeakMoment(l.dueDate!, h, m, now));
  }

  // Subscriptions: a recurring row that is not a plan and has not run out.
  final recurringMoments = <DateTime>[];
  for (final r in input.recurringList) {
    if (r.isInstallment || !r.reminderEnabled) continue;
    if (r.endDate != null && r.nextDate.isAfter(r.endDate!)) continue;
    final (h, m) = _hourMinute(r.reminderTime);
    recurringMoments.add(nextSpeakMoment(r.nextDate, h, m, now));
  }

  // Instalment plans: their own planner, the same one their scheduler uses.
  final planMoments = <DateTime>[];
  for (final r in input.recurringList) {
    if (!r.isInstallment || !r.reminderEnabled) continue;
    final plan =
        instalmentReminderPlan(r, now, leadDays: input.leadDays);
    if (plan == null) continue;
    planMoments.add(plan.dueMoment);
  }

  final dailyMoments = <DateTime>[];
  if (input.dailyOn) {
    final (h, m) = _hourMinute(input.dailyTime);
    dailyMoments.add(nextSpeakMoment(now, h, m, now));
  }

  final families = <ReminderAuditRow>[
    row('cards', input.cardsOn, cardMoments),
    row('loans', input.loansOn, loanMoments),
    row('certificates', input.certificatesOn, certMoments),
    row('recurring', input.recurringOn, recurringMoments),
    row('lended', input.lendedOn, lendedMoments),
    row('instalments', input.instalmentsOn, planMoments),
    row('daily', input.dailyOn, dailyMoments),
    row('budget', input.budgetAlertsOn, const [], onEvent: true),
  ];

  // جمعية: every circle by its own name, with its own switch.
  final circles = <ReminderAuditRow>[];
  for (final g in input.gam3yaList) {
    final plan = gam3yaReminderPlan(g, input.decidedIndicesOf(g), now);
    final moments = <DateTime>[if (plan != null) plan.speakAt];
    final state = !input.gam3yaOn || !g.reminderEnabled
        ? ReminderArmedState.off
        : (plan == null
            ? ReminderArmedState.nothingToRemind
            : ReminderArmedState.armed);
    circles.add(ReminderAuditRow(
      key: 'gam3ya:${g.id}',
      circleName: g.name,
      state: state,
      itemCount: moments.length,
      nextAt: state == ReminderArmedState.armed ? plan?.speakAt : null,
    ));
  }

  return ReminderAudit(families: families, circles: circles);
}
