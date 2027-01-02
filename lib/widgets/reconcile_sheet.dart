// The reconcile, as he asked for it: it takes the balance he has.
//
// What it used to do: compare the stored balance with the sum of the card's
// transactions and set the balance to that sum. The sum and the stored balance
// move together, so the gap between them never closes - posting the correction
// changed the sum by exactly the change it had just written. In his recording
// it wrote one correction, then offered the same change again, then a third
// time, and the balance never landed on the figure he knew.
//
// What it does now: the figure at the top is the balance it should be,
// prefilled with the stored balance, typed on the keypad. The line under it is
// the difference that will be written, and it follows the figure as he types.
// One apply writes one correction for that difference and sets the balance to
// his figure. The sum of the transactions is still on the card, below, as
// information: it says what the ledger comes to, not what the balance is being
// chased to.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../theme/ember.dart';
import '../theme/glass.dart';
import '../utils/numerals.dart';
import 'app_numeric_keypad.dart';
import 'entry_card.dart';

/// Opens the sheet and returns the figure he typed, or null if he closed it.
Future<double?> showReconcileSheet(BuildContext context, Account account) {
  return showGlassSheet<double>(
    context,
    builder: (_) => ReconcileSheet(accountId: account.id),
  );
}

class ReconcileSheet extends StatefulWidget {
  final String accountId;

  const ReconcileSheet({super.key, required this.accountId});

  @override
  State<ReconcileSheet> createState() => _ReconcileSheetState();
}

class _ReconcileSheetState extends State<ReconcileSheet> {
  TextEditingController? _ctrl;
  bool _showKeypad = true;

  /// The balance the sheet opened with, as a number. It is the starting point
  /// of the difference, and it is read once: the sheet's own figure is the
  /// target, and a rebuild must not overwrite what he has typed.
  double _stored = 0;
  bool _ready = false;

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  /// The figure in the field, as a number, or null when it is empty or still a
  /// half-typed expression.
  double? get _typed {
    final raw = Numerals.toLatin(_ctrl?.text ?? '').replaceAll(',', '').trim();
    if (raw.isEmpty || raw == '-') return null;
    return double.tryParse(raw);
  }

  /// The number as the field starts with it: no grouping, no currency, a
  /// leading minus for a card that is in debt.
  String _plain(double v) {
    final rounded = (v * 100).round() / 100;
    if (rounded == rounded.roundToDouble()) return rounded.toStringAsFixed(0);
    return rounded.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final lang = Localizations.localeOf(context).languageCode;
    final account = app.accountById(widget.accountId);
    if (account == null) return const SizedBox.shrink();

    if (!_ready) {
      _stored = account.balance;
      _ctrl = TextEditingController(text: _plain(_stored));
      _ready = true;
    }

    // The two numbers the card keeps: the stored balance is where the sheet
    // starts, and the transactions are what the ledger comes to, shown below
    // and never chased.
    final preview = app.accountReconcilePreview(account);
    final typed = _typed;
    final delta = typed == null ? null : typed - _stored;
    final moves = delta != null && delta.abs() >= 0.005;

    return EntryCard(
      title: l10n.cardDetail_reconcile,
      hero: EntryAmountHero(
        key: const Key('reconcileHero'),
        controller: _ctrl!,
        currencyLabel: emberCurrencyLabel(account.currency, lang),
        eyebrow: l10n.cardDetail_reconcileTarget,
        accent: Ember.accent,
        onTapAmount: () => setState(() => _showKeypad = true),
      ),
      extras: [
        // The difference, as a figure of its own: what the tap writes down.
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                moves
                    ? l10n.cardDetail_reconcileBodyChange(signedAmount(
                        delta.abs(), account.currency, delta >= 0 ? '+' : '-'))
                    : l10n.cardDetail_reconcileMatches,
                key: const Key('reconcileDifference'),
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, height: 1.4),
              ),
              const SizedBox(height: 6),
              // Information, not a target: what the transactions add up to.
              Text(
                l10n.cardDetail_reconcileComputed(
                    moneyAmount(preview.computed, account.currency)),
                key: const Key('reconcileComputed'),
                style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.6)),
              ),
              Text(
                l10n.cardDetail_reconcileBodyFrom(
                    preview.txCount, Numerals.count(preview.txCount)),
                style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.6)),
              ),
              const SizedBox(height: 8),
              Text(
                moves
                    ? l10n.cardDetail_reconcileWillSet(
                        moneyAmount(typed!, account.currency))
                    : l10n.cardDetail_reconcileMatches,
                style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.cardDetail_reconcileNote,
                style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.5)),
              ),
            ],
          ),
        ),
      ],
      keypad: _showKeypad && MediaQuery.of(context).viewInsets.bottom < 100
          ? AppNumericKeypad(
              key: const Key('reconcileKeypad'),
              ember: true,
              compact: true,
              controller: _ctrl!,
              onChanged: (_) => setState(() {}),
            )
          : null,
      saveLabel: l10n.cardDetail_reconcileApply,
      saveKey: const Key('reconcileApply'),
      onSave: moves ? () => Navigator.of(context).pop(typed) : null,
    );
  }
}
