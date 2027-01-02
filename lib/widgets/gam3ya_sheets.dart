// lib/widgets/gam3ya_sheets.dart
// note: Gam3ya payment log sheet (pre-filled with the period's due date, with
// editable amount, account, date, time and note), the payout log sheet, and
// the edit sheet for a recorded period (status switch, delete).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/snackbar.dart';
import '../theme/ember.dart';
import '../theme/glass.dart';
import 'app_numeric_keypad.dart';
import 'ember_date_sheet.dart';
import 'entry_card.dart';
import 'entry_fee_sheet.dart';

enum Gam3yaSheetMode { pay, payout, editPayout, edit }

Future<void> showGam3yaLogSheet(
  BuildContext context, {
  required Gam3ya circle,
  required Gam3yaSheetMode mode,
  int? index,
  Gam3yaPaymentRecord? record,
}) {
  return showGlassSheet<void>(
    context,
    builder: (_) => _Gam3yaLogSheet(
        circle: circle, mode: mode, index: index, record: record),
  );
}

class _Gam3yaLogSheet extends StatefulWidget {
  final Gam3ya circle;
  final Gam3yaSheetMode mode;
  final int? index;
  final Gam3yaPaymentRecord? record;
  const _Gam3yaLogSheet(
      {required this.circle, required this.mode, this.index, this.record});

  @override
  State<_Gam3yaLogSheet> createState() => _Gam3yaLogSheetState();
}

class _Gam3yaLogSheetState extends State<_Gam3yaLogSheet> {
  late DateTime _at;
  late bool _paid;
  String? _accountId;
  bool _noTx = false;
  // The fee on a payout: what it is, and where it is charged. A payout is
  // money in, so the charge comes off what arrived.
  String _feeText = '';
  String _feeTarget = 'same';
  String? _feeOtherId;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  // The card types its figure on its own keypad; the pad points at whichever
  // field was last tapped, and starts closed so the form opens on the rows.
  bool _showKeypad = false;
  TextEditingController? _amountTarget;

  bool get _isPayout =>
      widget.mode == Gam3yaSheetMode.payout ||
      widget.mode == Gam3yaSheetMode.editPayout;
  bool get _isEditPayout => widget.mode == Gam3yaSheetMode.editPayout;
  bool get _isEdit => widget.mode == Gam3yaSheetMode.edit;

  @override
  void initState() {
    super.initState();
    final g = widget.circle;
    final r = widget.record;
    final now = DateTime.now();
    if (r != null && _isEditPayout) {
      _at = r.date;
      _paid = true;
      _accountId = r.accountId ?? g.accountId;
      // Grouped like every other figure on the screen: the keypad groups what
      // he types, so a prefilled 5,000.00 that read 5000.00 was the one number
      // on the sheet without its separator.
      _amountCtrl = TextEditingController(
          text: groupThousandsText(r.amount.toStringAsFixed(2)));
      _noteCtrl = TextEditingController(text: r.notes);
    } else if (r != null) {
      _at = r.date;
      _paid = !r.isSkipped;
      _noTx = !r.isSkipped && r.transactionId == null;
      _accountId = r.accountId ?? g.accountId;
      _amountCtrl = TextEditingController(
          text: groupThousandsText(
              (r.isSkipped ? g.monthlyAmount : r.amount).toStringAsFixed(2)));
      _noteCtrl = TextEditingController(text: r.isSkipped ? '' : r.notes);
    } else if (_isPayout) {
      _at = now;
      _paid = true;
      _accountId = g.accountId;
      _amountCtrl = TextEditingController(
          text: groupThousandsText(g.payoutAmount.toStringAsFixed(2)));
      _noteCtrl = TextEditingController();
    } else {
      // Pre-filled with the period's own due date, current time of day.
      final due = g.dueDateForMonth(widget.index ?? 0);
      _at = DateTime(due.year, due.month, due.day, now.hour, now.minute);
      _paid = true;
      _accountId = g.accountId;
      _amountCtrl = TextEditingController(text: g.monthlyAmount.toStringAsFixed(2));
      _noteCtrl = TextEditingController();
    }
    _readExistingPayoutFee();
  }

  /// The payout being edited already carries a fee row, and the edit replaces
  /// its transaction - which takes the fee with it. Reading it is what stops a
  /// note-only edit from deleting the charge and putting the money back, with
  /// the chip showing "+ Extra fee" while he looks at it.
  ///
  /// It reads [AppProvider.transactions], so a list that has not loaded yet
  /// finds no fee and silently writes the payout without it: the old bug comes
  /// back if this runs before the provider has the ledger.
  void _readExistingPayoutFee() {
    if (!_isEditPayout) return;
    final txId = widget.record?.transactionId;
    if (txId == null) return;
    final app = context.read<AppProvider>();
    final fee = app.transactions
        .where((t) => t.feeGroupId == AppProvider.xfeeGroupIdFor(txId))
        .firstOrNull;
    if (fee == null) return;
    _feeText = fee.amount.toStringAsFixed(2);
    // The fee is stored on the balance account, which for a card is the
    // account it draws on. Comparing the raw ids called the same card two
    // different accounts, and the chip then said the charge came from
    // somewhere else.
    if (_accountId != null &&
        app.balanceAccountIdFor(fee.accountId) !=
            app.balanceAccountIdFor(_accountId!)) {
      _feeTarget = 'other';
      _feeOtherId = fee.accountId;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String _circleCurrency(AppProvider app) => widget.circle.currency.isEmpty
      ? app.settings.currency
      : widget.circle.currency;

  Future<void> _openFeeSheet() async {
    final app = context.read<AppProvider>();
    final feeDefault = feeAccountDefault(
      accounts: app.spendableAccounts,
      currencyCode: _circleCurrency(app),
      sameAccountCurrency: app
          .accountById(app.balanceAccountIdFor(_accountId ?? ''))
          ?.currency,
    );
    final currency = widget.circle.currency.isEmpty
        ? app.settings.currency
        : widget.circle.currency;
    final res = await showEntryFeeSheet(
      context,
      amountText: _feeText,
      target: _feeTarget == 'same' && feeDefault.target == 'other'
          ? 'other'
          : _feeTarget,
      otherId: _feeOtherId ?? feeDefault.otherId,
      currency: currency,
      currencyCode: currency,
      sameAccountName: _accountId == null
          ? currency
          : (app.accountById(_accountId!)?.name ?? currency),
      accounts: app.spendableAccounts,
    );
    if (res == null) return;
    setState(() {
      _feeText = res.amountText;
      _feeTarget = res.target;
      _feeOtherId = res.otherId;
    });
  }


  /// Runs a write and turns a cross-currency fee refusal into the sentence the
  /// provider carries, so an edit over old data says why instead of throwing
  /// into the void. The picker no longer offers those accounts; this is what
  /// catches a row that already has one.
  Future<bool> _guardFeeCurrency(Future<void> Function() write) async {
    try {
      await write();
      return true;
    } on FeeCurrencyMismatchException catch (e) {
      if (mounted) showAppSnackbar(context, e.message);
      return false;
    }
  }

  Future<void> _pickWhen() async {
    final picked = await showEmberDateTimeSheet(context, initial: _at);
    if (picked != null && mounted) setState(() => _at = picked);
  }

  Future<void> _pickAccount() async {
    final app = context.read<AppProvider>();
    final l10n = AppLocalizations.of(context)!;
    final picked = await showEmberAccountSheet(
      context,
      accounts: _isPayout
          ? app.spendableAccounts.where((a) => !a.isPaylater).toList()
          : app.spendableAccounts,
      selectedId: _accountId,
      title: _isPayout ? l10n.gam3ya_payoutTo : l10n.gam3ya_account,
      splitFormat: (v) => formatAmount(v, app.settings.currency),
    );
    if (picked == null || !mounted) return;
    setState(() => _accountId = picked.id);
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    final nav = Navigator.of(context);
    final amount = parseAmountText(_amountCtrl.text);
    final g = widget.circle;
    if (_isPayout) {
      if (_noTx && !_isEditPayout) {
        if (amount == null || amount <= 0) return;
        await app.markGam3yaPayoutReceivedOnly(g);
        if (mounted) nav.pop();
        return;
      }
      if (_accountId == null || amount == null || amount <= 0) return;
      final fee = parseAmountText(_feeText) ?? 0;
      final feeAcc = _feeTarget == 'other' ? _feeOtherId : _accountId;
      if (_isEditPayout) {
        if (!await _guardFeeCurrency(() => app.editGam3yaPayout(g,
                accountId: _accountId!,
                date: _at,
                amount: amount,
                notes: _noteCtrl.text.trim(),
                feeAmount: fee,
                feeAccountId: feeAcc))) {
          return;
        }
      } else {
        if (!await _guardFeeCurrency(() => app.receiveGam3yaPayout(g,
                accountId: _accountId!,
                date: _at,
                amount: amount,
                notes: _noteCtrl.text.trim(),
                feeAmount: fee,
                feeAccountId: feeAcc))) {
          return;
        }
      }
    } else if (_isEdit) {
      if (_paid && !_noTx && (_accountId == null || amount == null || amount <= 0)) return;
      await app.editGam3yaPeriod(widget.record!,
          paid: _paid,
          date: _at,
          amount: amount,
          accountId: _accountId,
          noTransaction: _noTx,
          notes: _noteCtrl.text.trim());
    } else {
      if ((!_noTx && _accountId == null) || amount == null || amount <= 0) {
        return;
      }
      await app.markGam3yaMonthPaid(g, widget.index!,
          noTransaction: _noTx,
          accountId: _accountId,
          date: _at,
          amount: amount,
          notes: _noteCtrl.text.trim());
    }
    if (mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final app = context.watch<AppProvider>();
    final localeName = Localizations.localeOf(context).languageCode;
    final title = _isEditPayout
        ? l10n.gam3ya_editPayoutTitle
        : _isPayout
            ? l10n.gam3ya_logPayoutTitle
            : (_isEdit
                ? l10n.gam3ya_editPeriodTitle
                : l10n.gam3ya_logPaymentTitle);
    final showMoney = _isPayout || _paid;
    final currency = _circleCurrency(app);
    return EntryCard(
      title: title,
      // The amount card above already carries the border and the fill, so the
      // rows under it are drawn flat: a Note row wearing the same chrome read
      // as a second card, not as the next line of this one.
      flatRows: true,
      hero: showMoney
          ? EntryAmountHero(
              key: const Key('gam3yaAmount'),
              // The figure itself answers the tap that raises the keypad: the
              // hero now holds the account line too, and tapping the hero
              // could land on that instead.
              amountKey: const Key('gam3yaAmountTap'),
              controller: _amountCtrl,
              currencyLabel: emberCurrencyLabel(currency, localeName),
              // The circle's own name sits over the figure, inside the card;
              // it was printed under the card in dim grey, where it read as a
              // caption for the screen rather than as what is being paid.
              eyebrow: widget.circle.name,
              meta: emberDateTime(_at, localeName, withWeekday: true),
              accent: Ember.accent,
              onTapAmount: () => setState(() {
                _amountTarget = null;
                _showKeypad = true;
              }),
              onTapMeta: _pickWhen,
              underAmount: (!(_noTx && !_isEditPayout))
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // The account is a line inside the amount card, the
                        // same as the confirm-payment sheet: two sheets that
                        // disagree about where the account lives is one
                        // design too many.
                        if (app.accountById(_accountId ?? '') != null)
                          InkWell(
                            key: const Key('gam3yaAccountRow'),
                            onTap: _pickAccount,
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 2),
                              child: Row(children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Color(app
                                        .accountById(_accountId ?? '')!
                                        .colorValue),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    app.accountById(_accountId ?? '')!.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded,
                                    size: 18),
                              ]),
                            ),
                          ),
                        Builder(builder: (ctx) {
                      final feeDefault = feeAccountDefault(
                        accounts: app.spendableAccounts,
                        currencyCode: currency,
                        sameAccountCurrency: app
                            .accountById(
                                app.balanceAccountIdFor(_accountId ?? ''))
                            ?.currency,
                      );
                      return EntryFeeChip(
                        key: const Key('gam3yaPayoutFee'),
                        amountText: _feeText,
                        currency: currency,
                        accent: Ember.accent,
                        available: feeDefault.available,
                        onUnavailable: () => showAppSnackbar(
                            ctx, l10n.entry_fee_noSameCurrencyAccount),
                        onTap: _openFeeSheet,
                      );
                    }),
                      ],
                    )
                  : null,
            )
          : null,
      underHero: [
        if (_isEdit)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SegmentedButton<bool>(
              key: const Key('gam3yaStatus'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(l10n.gam3ya_markAsPaid)),
                ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.skip_next_rounded, size: 16),
                    label: Text(l10n.gam3ya_skip)),
              ],
              selected: {_paid},
              onSelectionChanged: (s) => setState(() => _paid = s.first),
            ),
          ),
      ],
      rows: [
        if (showMoney)
          EntryTextRow(
            rowKey: const Key('gam3yaNote'),
            icon: Icons.notes_rounded,
            label: l10n.gam3ya_note,
            controller: _noteCtrl,
            hint: l10n.gam3ya_note,
            maxLines: 2,
            accent: Ember.accent,
            onChanged: (_) => setState(() {}),
          ),
      ],
      extras: [
        if (_isPayout && !_isEditPayout) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            key: const Key('gam3yaReceivedOnly'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46)),
            onPressed: () async {
              final app = context.read<AppProvider>();
              final nav = Navigator.of(context);
              await app.markGam3yaPayoutReceivedOnly(widget.circle);
              if (mounted) nav.pop();
            },
            child: const Text('Mark received only (no transaction)'),
          ),
        ],
        if (_isEditPayout) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('gam3yaUndoPayout'),
            style: OutlinedButton.styleFrom(
              foregroundColor: kDangerColor,
              minimumSize: const Size.fromHeight(46),
              side: BorderSide(color: kDangerColor.withValues(alpha: 0.5)),
            ),
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: Text(l10n.gam3ya_markUnreceived),
            onPressed: () async {
              final nav = Navigator.of(context);
              await app.undoGam3yaPayout(widget.circle);
              nav.pop();
            },
          ),
        ],
        if (_isEdit) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('gam3yaDelete'),
            style: OutlinedButton.styleFrom(
              foregroundColor: kDangerColor,
              minimumSize: const Size.fromHeight(46),
              side: BorderSide(color: kDangerColor.withValues(alpha: 0.5)),
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(l10n.payEdit_delete),
            onPressed: () async {
              final nav = Navigator.of(context);
              await app.unmarkGam3yaMonthPaid(widget.record!);
              nav.pop();
            },
          ),
        ],
      ],
      keypad: _showKeypad && MediaQuery.of(context).viewInsets.bottom < 100
          ? AppNumericKeypad(
              ember: true,
              compact: true,
              controller: _amountTarget ?? _amountCtrl,
              onChanged: (_) => setState(() {}),
            )
          : null,
      saveLabel: _isEditPayout
          ? l10n.gam3ya_save
          : _isPayout
              ? l10n.gam3ya_logPayoutTitle
              : (_isEdit ? l10n.gam3ya_save : l10n.gam3ya_logPaymentTitle),
      saveKey: const Key('gam3yaSave'),
      onSave: () {
        AppHaptics.tap(context, HapticStrength.light);
        _save();
      },
    );
  }
}
