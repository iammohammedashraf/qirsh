// lib/screens/card_statement_screen.dart
//
// Where the statement figure is typed, because it never arrives as a message.
//
// His statement comes to his email («كشف الحساب بيوصلني ايميل»), which this app
// cannot read, so the reader can never fill this in. The slot still earns its
// place: the bank's figure is right even when the app has missed an entry, and
// it is the number he is actually asked to pay. He types it here with the
// statement it belongs to, and the card page shows it while that statement is
// the open one - then goes back to its own arithmetic once the cycle moves on,
// because a statement amount that outlives its statement is a wrong number.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/ember.dart';
import '../utils/numerals.dart';
import '../widgets/app_numeric_keypad.dart';
import '../widgets/entry_card.dart';
import '../widgets/motion.dart';

class CardStatementScreen extends StatefulWidget {
  const CardStatementScreen({super.key, required this.account});

  final Account account;

  @override
  State<CardStatementScreen> createState() => _CardStatementScreenState();
}

class _CardStatementScreenState extends State<CardStatementScreen> {
  late final TextEditingController _amount;
  late DateTime _date;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    final account = app.accountById(widget.account.id) ?? widget.account;
    final calculated = app.getCreditCardStatement(account);
    final stored = account.statementAmount;
    _amount = TextEditingController(
        text: stored == null ? '' : Numerals.amount(stored));
    final storedOn = account.statementAmountDate == null
        ? null
        : DateTime.tryParse(account.statementAmountDate!);
    _date = storedOn ??
        calculated.statementDate ??
        DateTime(DateTime.now().year, DateTime.now().month, 1);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    final raw = Numerals.toLatin(_amount.text).replaceAll(',', '.').trim();
    final amount = double.tryParse(raw);
    if (amount == null || amount <= 0) return;
    final account = app.accountById(widget.account.id) ?? widget.account;
    await app.setCardStatement(
      account: account,
      amount: amount,
      closedOn: DateTime(_date.year, _date.month, _date.day),
      source: StatementSource.typed,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _clear() async {
    final app = context.read<AppProvider>();
    final account = app.accountById(widget.account.id) ?? widget.account;
    await app.setCardStatement(
      account: account,
      amount: null,
      closedOn: null,
      source: StatementSource.calculated,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  /// The amount's unit, as the card writes it.
  String _currencyLabel(AppProvider app, Account account) =>
      emberCurrencyLabel(
          account.currency, Localizations.localeOf(context).languageCode);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final account = app.accountById(widget.account.id) ?? widget.account;
    // Typed explicitly, and non-nullable: getCreditCardStatement builds and
    // returns the statement in every branch, so there is no absent case to
    // guard. Written out so a reader does not have to open the provider to
    // know that.
    final CreditCardStatement statement =
        app.getCreditCardStatement(account);
    final fmt =
        DateFormat('d MMM yyyy', Localizations.localeOf(context).toString());
    final hasStored = account.statementAmount != null;
    final gap = statement.statementGap;
    final hasGap = gap != null && gap.abs() >= 0.005;
    // One unit for the whole card: the hero writes it through the same helper,
    // so the block below cannot say "ج.م" under a figure that says
    // "جنيه مصري".
    final unit = _currencyLabel(app, account);
    String money(double v) => '${Numerals.amount(v.abs())} $unit';

    return Scaffold(
      body: SafeArea(
        child: EntryCard(
          title: l10n.bank_statementEntryTitle,
          hero: EntryAmountHero(
            key: const Key('card_statement_amount'),
            controller: _amount,
            currencyLabel: _currencyLabel(app, account),
            eyebrow: l10n.bank_statementEntryAmount,
            accent: Ember.accent,
            dotColor: null,
            onTapAmount: () => setState(() => _showKeypad = true),
          ),
          rows: [
            EntryChoiceRow(
              rowKey: const Key('card_statement_date'),
              icon: Icons.event_outlined,
              label: l10n.bank_statementEntryDate,
              value: fmt.format(_date),
              placeholder: l10n.bank_statementEntryDate,
              onTap: _pickDate,
            ),
          ],
          extras: [
            Text(
              l10n.bank_statementEntryIntro,
              style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: cs.onSurface.withValues(alpha: 0.7)),
            ),
            // The gap: the statement's own figure against the app's, both
            // shown, the distance named, and one tap to write it down. It is
            // drawn only when the two disagree, and it never acts by itself.
            if (hasGap) ...[
              const SizedBox(height: 14),
              Container(
                key: const Key('card_statement_gap'),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.statementGap_title,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.statementGap_stated(money(
                          statement.statedStatementBalance ?? 0)),
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                    Text(
                      l10n.statementGap_computed(
                          money(statement.computedStatementBalance)),
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: cs.onSurface.withValues(alpha: 0.7)),
                    ),
                    const SizedBox(height: 2),
                    // The figure the whole block exists for. Both figures are
                    // above it, so the gap is printed as a number of its own
                    // and says which side is higher: the amount the tap is
                    // about to record, before he taps.
                    Text(
                      gap > 0
                          ? l10n.statementGap_statementHigher(money(gap))
                          : l10n.statementGap_appHigher(money(gap)),
                      style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.statementGap_note,
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          color: cs.onSurface.withValues(alpha: 0.55)),
                    ),
                    const SizedBox(height: 6),
                    PressLift(
                      listenOnly: true,
                      borderRadius: BorderRadius.circular(12),
                      shadowBlur: 8,
                      child: InkWell(
                        key: const Key('card_statement_gapRecord'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          await app.recordStatementGap(account.id);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                          child: Row(
                            children: [
                              Icon(Icons.rule_rounded,
                                  size: 18, color: cs.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  l10n.statementGap_record,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            // The app's own figure stands on its own only when there is no gap
            // block above it: inside the block it is already named, and the
            // same number twice on one card reads as two different numbers.
            if (!hasGap) ...[
              const SizedBox(height: 10),
              Text(
                l10n.bank_statementEntryCalculated(
                    '${Numerals.amount(statement.computedStatementBalance)} '
                    '${Numerals.currency(account.currency)}'),
                style: TextStyle(
                    fontSize: 11.5, color: cs.onSurface.withValues(alpha: 0.5)),
              ),
            ],
            if (hasStored) ...[
              const SizedBox(height: 6),
              TextButton(
                key: const Key('card_statement_clear'),
                onPressed: _clear,
                child: Text(l10n.bank_statementEntryClear),
              ),
            ],
          ],
          keypad: _showKeypad && MediaQuery.of(context).viewInsets.bottom < 100
              ? AppNumericKeypad(
                  key: const Key('card_statement_keypad'),
                  compact: true,
                  controller: _amount,
                  onChanged: (_) => setState(() {}),
                )
              : null,
          saveLabel: l10n.bank_statementEntrySave,
          saveKey: const Key('card_statement_save'),
          onSave: _save,
        ),
      ),
    );
  }
}
