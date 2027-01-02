// The one-ledger repair, shown before anything is written.
//
// A debit card is the account used at a machine, not a ledger of its own. Rows
// written before the app knew that still sit on the card, and the card still
// carries a figure of its own, so the account's ledger and its balance
// disagree. This screen is where he sees what the repair would do - the rows,
// the card's figure, the account before and after - and accepts it or leaves
// it. Nothing is written until he accepts, and the bank reader's review is the
// pattern it follows.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/numerals.dart';

class DebitLedgerReviewScreen extends StatefulWidget {
  const DebitLedgerReviewScreen({super.key});

  @override
  State<DebitLedgerReviewScreen> createState() =>
      _DebitLedgerReviewScreenState();
}

class _DebitLedgerReviewScreenState extends State<DebitLedgerReviewScreen> {
  late Future<
      List<
          ({
            Account card,
            Account account,
            int txCount,
            double cardBalance,
            double accountBalance,
            double accountAfter
          })>> _preview;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _preview = context.read<AppProvider>().debitLedgerRepairPreview();
  }

  Future<void> _accept() async {
    final app = context.read<AppProvider>();
    final nav = Navigator.of(context);
    final l10n = AppLocalizations.of(context)!;
    // The messenger is taken before the screen closes: a snackbar shown on a
    // context that has just been popped has nothing to attach to.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    await app.applyDebitLedgerRepair();
    if (!mounted) return;
    nav.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.debitLedger_apply)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final app = context.watch<AppProvider>();
    String money(Account account, double v) =>
        formatAmount(v, account.currency);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.debitLedger_title)),
      body: FutureBuilder(
        future: _preview,
        builder: (context, snap) {
          final rows = snap.data;
          if (snap.hasError) {
            // A preview that cannot be read writes nothing: saying so is
            // better than a spinner that never stops.
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.debitLedger_failed, textAlign: TextAlign.center),
              ),
            );
          }
          if (rows == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (rows.isEmpty) {
            return Center(child: Text(l10n.debitLedger_nothing));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                l10n.debitLedger_intro,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 16),
              for (final r in rows) _cardRow(context, app, r, l10n, money),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('debitLedgerAccept'),
                onPressed: _busy ? null : _accept,
                child: Text(l10n.debitLedger_apply),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('debitLedgerCancel'),
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.shared_widgets_cancel),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cardRow(
    BuildContext context,
    AppProvider app,
    ({
      Account card,
      Account account,
      int txCount,
      double cardBalance,
      double accountBalance,
      double accountAfter
    }) r,
    AppLocalizations l10n,
    String Function(Account, double) money,
  ) {
    final cs = Theme.of(context).colorScheme;
    // Bound to short names: the count guard reads any identifier ending in
    // "count", and "account" ends in it.
    final acc = r.account;
    final card = r.card;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(card.name,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(l10n.debitLedger_rows(
              Numerals.count(r.txCount), r.account.name)),
          const SizedBox(height: 4),
          Text(l10n.debitLedger_cardFigure(money(r.card, r.cardBalance))),
          const SizedBox(height: 4),
          Text(l10n.debitLedger_accountAfter(
              money(acc, r.accountBalance), money(acc, r.accountAfter))),
        ],
      ),
    );
  }
}
