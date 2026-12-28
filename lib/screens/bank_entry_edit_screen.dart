// lib/screens/bank_entry_edit_screen.dart
//
// The bank reader's one form: what the message will write, before it writes it
// and after.
//
// The reading is a starting point, not a verdict. Here he can change the
// amount, the account the money left, the category, the date, whether it is a
// transfer at all, and - when it is - the account it went to. A pending
// message keeps these changes until he accepts it; an accepted one is rewritten
// from them, and the entry it wrote goes to the trash first so it can be
// brought back.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';
import '../services/bank_message_parser.dart';
import '../theme/ember.dart';
import '../widgets/app_numeric_keypad.dart';
import '../widgets/entry_card.dart';
import '../utils/numerals.dart';

class BankEntryEditScreen extends StatefulWidget {
  const BankEntryEditScreen({super.key, required this.message});

  final BankMessage message;

  @override
  State<BankEntryEditScreen> createState() => _BankEntryEditScreenState();
}

class _BankEntryEditScreenState extends State<BankEntryEditScreen> {
  late final TextEditingController _amount;
  late final TextEditingController _fee;
  late final TextEditingController _description;
  DateTime _date = DateTime.now();
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  bool _isTransfer = false;
  bool _saving = false;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    final m = widget.message;
    final draft = m.draft;
    final parse = m.parse;

    final amount = draft?.amount ?? parse?.amount ?? 0;
    // The figures follow the app's numeral setting like every other figure:
    // an Arabic screen prefills ٥٢٠٠٫٠٠, and the field reads it back to 123
    // when it is saved.
    _amount = TextEditingController(
        text: amount == 0 ? '' : Numerals.amount(amount));
    final fee = draft?.feeAmount ?? parse?.feeAmount;
    _fee = TextEditingController(
        text: fee == null ? '' : Numerals.amount(fee));
    _description = TextEditingController(
        text: draft?.description ?? parse?.merchant ?? '');

    _date = draft?.date ?? parse?.date ?? m.receivedAt;
    _isTransfer = draft?.isTransfer ?? (parse?.kind == BankMessageKind.transfer);

    final from = _findAccount(app, draft?.accountId, parse?.last4);
    final to = _findAccount(app, draft?.toAccountId, parse?.toLast4);
    if (parse?.kind == BankMessageKind.payment) {
      // He paid the card. The message names the card and never the account the
      // money left, so the card is the destination and the account is his to
      // pick: an empty picker is the question, not a missing value.
      _isTransfer = true;
      _toAccountId = to?.id ?? from?.id;
      _accountId = draft?.accountId;
    } else {
      _accountId =
          from?.id ?? (app.accounts.isEmpty ? null : app.accounts.first.id);
      _toAccountId = to?.id;
    }
    _categoryId = draft?.categoryId ?? app.settings.bankDefaultCategory;
  }

  Account? _findAccount(AppProvider app, String? id, String? last4) {
    if (id != null && id.isNotEmpty) {
      for (final a in app.accounts) {
        if (a.id == id) return a;
      }
    }
    if (last4 != null && last4.isNotEmpty) {
      for (final a in app.accounts) {
        if (a.cardNumberLast4 == last4) return a;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _amount.dispose();
    _fee.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    final amount = double.tryParse(Numerals.toLatin(_amount.text).replaceAll(',', '.'));
    if (amount == null || amount <= 0) return;
    final fee = double.tryParse(Numerals.toLatin(_fee.text).replaceAll(',', '.'));
    setState(() => _saving = true);
    final draft = BankDraft(
      amount: amount,
      date: _date,
      // An empty field is not an instruction to write an empty description:
      // null leaves the reader's own reading in place.
      description:
          _description.text.trim().isEmpty ? null : _description.text.trim(),
      accountId: _accountId,
      categoryId: _isTransfer ? null : _categoryId,
      toAccountId: _isTransfer ? _toAccountId : null,
      isTransfer: _isTransfer,
      feeAmount: _isTransfer ? (fee ?? 0) : null,
    );
    final outcome = await app.saveBankEdit(widget.message, draft);
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop(outcome);
  }

  /// The account's name, or an empty string while none is chosen.
  String _accountName(List<Account> accounts, String? id) {
    if (id == null) return '';
    for (final a in accounts) {
      if (a.id == id) return a.name;
    }
    return '';
  }

  /// A category's name as the sheet lists it: a sub-category carries its
  /// parent's name in front, so two children called the same thing on
  /// different parents cannot be picked blind.
  String _categoryLabel(List<AppCategory> categories, String? id) {
    if (id == null) return '';
    AppCategory? chosen;
    for (final c in categories) {
      if (c.id == id) chosen = c;
    }
    if (chosen == null) return '';
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    String nameOf(AppCategory c) =>
        (arabic && c.nameAr.isNotEmpty) ? c.nameAr : c.name;
    if (chosen.isSubcategory) {
      for (final p in categories) {
        if (p.id == chosen.parentId) {
          return '${nameOf(p)} › ${nameOf(chosen)}';
        }
      }
    }
    return nameOf(chosen);
  }
  /// The amount's unit, as the card writes it.
  String get _currencyLabel {
    final app = context.read<AppProvider>();
    String code = app.settings.currency;
    for (final a in app.accounts) {
      if (a.id == _accountId) code = a.currency;
    }
    return emberCurrencyLabel(
        code, Localizations.localeOf(context).languageCode);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final parse = widget.message.parse;
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final fmt = DateFormat('d MMM yyyy', Localizations.localeOf(context).toString());
    final accounts = app.accounts;
    // His categories, not the app's own: the system buckets (uncategorised,
    // transfer, investment) are not choices a bank message is filed under, and
    // listing them here put "Uncategorised" at the top of the list among his.
    final categories = app.userCategories
        .where((c) => c.type != 'transfer' && c.type != 'investment')
        .toList();

    Future<void> pickAccount({required bool to}) async {
      final picked = await showEmberOptionSheet<String>(
        context,
        title: to
            ? l10n.bank_editToAccount
            : (parse?.kind == BankMessageKind.payment
                ? l10n.bank_editPaidFrom
                : l10n.bank_editAccount),
        selected: to ? _toAccountId : _accountId,
        options: [
          for (final a in accounts) (a.name, a.id),
        ],
      );
      if (picked == null) return;
      setState(() {
        if (to) {
          _toAccountId = picked;
        } else {
          _accountId = picked;
        }
      });
    }

    Future<void> pickCategory() async {
      final picked = await showEmberOptionSheet<String>(
        context,
        title: l10n.bank_editCategory,
        selected: _categoryId,
        options: [
          for (final c in categories) (_categoryLabel(categories, c.id), c.id),
        ],
      );
      if (picked == null) return;
      setState(() => _categoryId = picked);
    }

    return Scaffold(
      body: SafeArea(
        child: EntryCard(
          title: l10n.bank_editTitle,
          hero: EntryAmountHero(
            key: const Key('bank_edit_amount'),
            controller: _amount,
            currencyLabel: _currencyLabel,
            eyebrow: l10n.bank_editAmount,
            accent: Ember.accent,
            // No dot: it is decoration with no meaning, and on this card it
            // was the only one, so it read as an unread badge beside the
            // figure.
            dotColor: null,
            onTapAmount: () => setState(() => _showKeypad = true),
          ),
          rows: [
            EntryTextRow(
              rowKey: const Key('bank_edit_description'),
              icon: Icons.notes_rounded,
              label: l10n.bank_editDescription,
              controller: _description,
              hint: l10n.bank_editDescription,
            ),
            EntryChoiceRow(
              rowKey: const Key('bank_edit_account'),
              icon: Icons.account_balance_wallet_outlined,
              label: parse?.kind == BankMessageKind.payment
                  ? l10n.bank_editPaidFrom
                  : l10n.bank_editAccount,
              value: _accountName(accounts, _accountId),
              placeholder: l10n.bank_editAccount,
              onTap: () => pickAccount(to: false),
            ),
            if (_isTransfer)
              EntryChoiceRow(
                rowKey: const Key('bank_edit_to_account'),
                icon: Icons.south_east_rounded,
                label: l10n.bank_editToAccount,
                value: _accountName(accounts, _toAccountId),
                placeholder: l10n.bank_editToAccount,
                onTap: () => pickAccount(to: true),
              ),
            if (_isTransfer)
              EntryTextRow(
                rowKey: const Key('bank_edit_fee'),
                icon: Icons.percent_rounded,
                label: l10n.bank_editFee,
                controller: _fee,
                hint: l10n.bank_editFeeSub,
              )
            else
              EntryChoiceRow(
                rowKey: const Key('bank_edit_category'),
                icon: Icons.label_outline_rounded,
                label: l10n.bank_editCategory,
                value: _categoryLabel(categories, _categoryId),
                placeholder: l10n.bank_editCategory,
                onTap: pickCategory,
              ),
            EntryChoiceRow(
              rowKey: const Key('bank_edit_date'),
              icon: Icons.event_outlined,
              label: l10n.bank_editDate,
              value: fmt.format(_date),
              placeholder: l10n.bank_editDate,
              onTap: _pickDate,
            ),
          ],
          extras: [
            // A row of its own rather than a SwitchListTile: that one measures
            // the helper line against the switch and the line came out cut
            // mid-sentence ("Money moving between two of your accounts, not"),
            // which reads as a broken sentence rather than as a rule.
            Row(
              key: const Key('bank_edit_transfer'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.bank_editTransfer,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(
                        l10n.bank_editTransferSub,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: cs.onSurface.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch.adaptive(
                  value: _isTransfer,
                  onChanged: (v) => setState(() => _isTransfer = v),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              widget.message.isAccepted
                  ? l10n.bank_editNoteAccepted
                  : l10n.bank_editNotePending,
              style: TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: cs.onSurface.withValues(alpha: 0.55)),
            ),
          ],
          keypad: _showKeypad && MediaQuery.of(context).viewInsets.bottom < 100
              ? AppNumericKeypad(
                  key: const Key('bank_edit_keypad'),
                  compact: true,
                  controller: _amount,
                  onChanged: (_) => setState(() {}),
                )
              : null,
          saveLabel: l10n.bank_editSave,
          saveKey: const Key('bank_edit_save'),
          // One accent for the action, not one per record: the same Save on
          // two entry cards was coral on one and blue-violet on the other, and
          // the colour said nothing a word on the card did not.
          saveColor: Ember.saveExpense,
          onSave: _saving ? null : _save,
        ),
      ),
    );
  }
}
