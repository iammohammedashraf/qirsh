part of 'app_provider.dart';

// The reader's engine: which account a message belongs to, which two
// messages are one transfer, and what accepting one writes. Moved out of
// app_provider.dart unchanged - this file is a move, not a rewrite - so the
// pairing can be read on its own instead of inside a ten-thousand-line
// provider. It is a part of that library rather than an import so that the
// private helpers it shares with the provider stay private.

extension BankReaderEngine on AppProvider {
  /// The account a message is about: his choice first, then the card digits
  /// the message carries, then the sender map he set. Nothing is inferred
  /// beyond those three.
  Account? accountForMessage(BankMessage m) {
    final byChoice = _accountByIdOrNull(m.draft?.accountId);
    if (byChoice != null) return byChoice;
    final byDigits = _accountForLast4(m.parse?.last4);
    if (byDigits != null) return byDigits;
    final mapped = settings.bankSenderAccounts[m.sender] ??
        settings.bankSenderAccounts.entries
            .where((e) => BankMessageParser.senderMatches(m.sender, e.key))
            .map((e) => e.value)
            .firstOrNull;
    return _accountByIdOrNull(mapped);
  }

  /// The two-leg transfer the messages describe, found rather than picked.
  ///
  /// His rule: money leaving one of his accounts and money arriving in another
  /// of his accounts, for the same amount, inside the gap he set, is one
  /// transfer - not an expense plus an income. The pairing is by amount and
  /// time, nearest first, and each message pairs at most once. A message that
  /// could pair with two others goes to the nearest, which is the only
  /// judgement in here.
  List<BankTransferPair> get pendingTransferPairs {
    final gap = Duration(minutes: settings.bankTransferGapMinutes);
    final pending = bankMessages.where((m) => m.isPending).toList();

    final outs = <_Leg>[];
    final ins = <_Leg>[];
    for (final m in pending) {
      final parse = m.parse;
      final amount = m.draft?.amount ?? parse?.amount;
      if (amount == null || amount <= 0) continue;
      final account = accountForMessage(m);
      if (account == null) continue;
      final forced = m.draft?.isTransfer;
      if (forced == false) continue;
      final isOut = forced == true || parse?.kind == BankMessageKind.charge;
      final isIn = parse?.kind == BankMessageKind.payment;
      // The clock the gap is measured on is when the phone got each message,
      // not the day the bank printed inside it: a message says "23/12" and
      // nothing finer, and two messages on one day would always look
      // simultaneous.
      if (isOut) {
        outs.add(_Leg(m, account, amount, m.receivedAt));
      } else if (isIn) {
        ins.add(_Leg(m, account, amount, m.receivedAt));
      }
    }

    final candidates = <_PairCandidate>[];
    for (final o in outs) {
      for (final i in ins) {
        if (o.account.id == i.account.id) continue;
        if ((o.amount - i.amount).abs() >= 0.01) continue;
        final diff = o.when.difference(i.when).abs();
        if (diff > gap) continue;
        candidates.add(_PairCandidate(o, i, diff));
      }
    }
    candidates.sort((a, b) => a.gap.compareTo(b.gap));

    final used = <String>{};
    final pairs = <BankTransferPair>[];
    for (final c in candidates) {
      if (used.contains(c.out.message.id) ||
          used.contains(c.incoming.message.id)) {
        continue;
      }
      used.add(c.out.message.id);
      used.add(c.incoming.message.id);
      pairs.add(BankTransferPair(
        out: c.out.message,
        incoming: c.incoming.message,
        from: c.out.account,
        to: c.incoming.account,
        amount: c.out.amount,
      ));
    }
    return pairs;
  }

  /// Pairs that are one fee away from being a transfer: money left one of his
  /// accounts and arrived in another inside the gap, and the amounts differ by
  /// what a transfer fee would be. He confirms them in one tap; the engine
  /// never decides them, because "nearly the same" is not "the same".
  List<BankTransferPair> get probableTransferPairs {
    final exact = pendingTransferPairs;
    final used = <String>{
      for (final p in exact) ...[p.out.id, p.incoming.id],
    };
    final gap = Duration(minutes: settings.bankTransferGapMinutes);

    final outs = <_Leg>[];
    final ins = <_Leg>[];
    for (final m in bankMessages.where((m) => m.isPending)) {
      if (used.contains(m.id)) continue;
      final parse = m.parse;
      final amount = m.draft?.amount ?? parse?.amount;
      if (amount == null || amount <= 0) continue;
      final account = accountForMessage(m);
      if (account == null) continue;
      if (m.draft?.isTransfer == false) continue;
      final when = m.receivedAt;
      if (parse?.kind == BankMessageKind.charge) {
        outs.add(_Leg(m, account, amount, when));
      } else if (parse?.kind == BankMessageKind.payment) {
        ins.add(_Leg(m, account, amount, when));
      }
    }

    final pairs = <BankTransferPair>[];
    final seen = <String>{};
    for (final o in outs) {
      for (final i in ins) {
        if (o.account.id == i.account.id) continue;
        if (seen.contains(o.message.id) || seen.contains(i.message.id)) continue;
        if (o.when.difference(i.when).abs() > gap) continue;
        final difference = o.amount - i.amount;
        // The credit is smaller by a fee: a transfer that owns its fee. The
        // window is the larger of 5% of what left and 25, because a fee is a
        // share of a big transfer and a flat charge on a small one - on 25
        // pounds a fee is most of the amount, and the case he described would
        // never surface if the test were a percentage alone. Being generous
        // costs nothing here: this only offers him a pairing to confirm.
        final window = o.amount * 0.05 > 25 ? o.amount * 0.05 : 25.0;
        if (difference <= 0.01 || difference > window) continue;
        seen.add(o.message.id);
        seen.add(i.message.id);
        pairs.add(BankTransferPair(
          out: o.message,
          incoming: i.message,
          from: o.account,
          to: i.account,
          amount: o.amount,
          probableFee: difference,
        ));
      }
    }
    return pairs;
  }

  /// Writes one paired transfer and marks both messages accepted, or rejects
  /// both. Nothing is written for a rejection, and the pair is never half
  /// written: either the two legs exist or neither does.
  Future<BankDecision> decideTransferPair(BankTransferPair pair,
      {required bool accept}) async {
    if (!accept) {
      await _writeBankDecision(pair.out.id, 'rejected', null);
      await _writeBankDecision(pair.incoming.id, 'rejected', null);
      await loadBankMessages();
      notifyChanged();
      return BankDecision.rejected;
    }

    final entry = await addTransfer(
      fromId: pair.from.id,
      toId: pair.to.id,
      fromAmount: pair.amount,
      note: '${pair.out.body}\n${pair.incoming.body}',
      date: pair.out.draft?.date ??
          pair.out.parse?.date ??
          pair.out.receivedAt,
      feeAmount: pair.probableFee > 0
          ? pair.probableFee
          : (pair.out.draft?.feeAmount ?? pair.out.parse?.feeAmount ?? 0),
      feeAccountId: pair.from.id,
    );
    if (entry == null) return BankDecision.needsDestination;

    await _writeBankDecision(pair.out.id, 'accepted', entry.id);
    await _writeBankDecision(pair.incoming.id, 'accepted', entry.id);
    await loadBankMessages();
    notifyChanged();
    return BankDecision.transferWritten;
  }

  /// Saves what he changed about a message. A pending message keeps the edit
  /// until he accepts it; an accepted one is rewritten with it.
  Future<BankDecision> saveBankEdit(BankMessage m, BankDraft draft) async {
    await AppDatabase.instance.customStatement(
      'UPDATE bank_messages SET draft_json = ?, edited_at = ? WHERE id = ?',
      [
        draft.isEmpty ? null : jsonEncode(draft.toJson()),
        DateTime.now().toIso8601String(),
        m.id,
      ],
    );
    await loadBankMessages();
    final fresh = bankMessages.firstWhere((x) => x.id == m.id, orElse: () => m);
    if (fresh.isAccepted) {
      // An accepted message has an entry behind it, so an edit is a rewrite:
      // the entry goes (through the trash, so it can come back) and the
      // corrected one is written from the same message.
      if (fresh.transactionId != null) {
        await deleteTransactionWithUndo(fresh.transactionId!);
        await AppDatabase.instance.customStatement(
          'UPDATE bank_messages SET transaction_id = NULL, decided_at = NULL, '
          'state = ? WHERE id = ?',
          ['pending', fresh.id],
        );
        await loadBankMessages();
      }
      final again = bankMessages.firstWhere((x) => x.id == m.id,
          orElse: () => fresh);
      return decideBankMessage(again, accept: true);
    }
    notifyChanged();
    return BankDecision.acceptedNothing;
  }

  /// Removes the messages he has decided about, and nothing else: the entries
  /// they wrote stay, because they are his records now and not the reader's.
  Future<int> clearDecidedBankMessages() async {
    final before = bankMessages.length;
    await AppDatabase.instance.customStatement(
      "DELETE FROM bank_messages WHERE state != 'pending'",
    );
    await loadBankMessages();
    notifyChanged();
    return before - bankMessages.length;
  }

  Account? _accountByIdOrNull(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// The card or account a message is about, by its last four digits.
  Account? _accountForLast4(String? last4) {
    if (last4 == null || last4.isEmpty) return null;
    for (final a in accounts) {
      if (a.cardNumberLast4 == last4) return a;
    }
    return null;
  }

  Future<void> _writeBankDecision(
      String id, String state, String? transactionId) async {
    await AppDatabase.instance.customStatement(
      'UPDATE bank_messages SET state = ?, transaction_id = ?, decided_at = ? WHERE id = ?',
      [state, transactionId, DateTime.now().toIso8601String(), id],
    );
  }

  /// Stores the statement figure with the statement it belongs to: what the
  /// bank stated when he accepts a statement message, or what he typed on the
  /// card's own screen when the message never arrived.
  Future<void> setCardStatement({
    required Account account,
    required double? amount,
    required DateTime? closedOn,
    required StatementSource source,
    double? minimumDue,
    DateTime? dueDate,
  }) async {
    await updateAccount(account.copyWith(
      statementAmount: amount,
      statementAmountDate: closedOn?.toIso8601String(),
      statementAmountSource: source.key,
      // The minimum and the due date belong to the statement the amount does:
      // the card reads them while that statement is current and goes back to
      // its own rule when the cycle moves.
      statementMinimumDue: minimumDue,
      statementMinimumDueDate:
          minimumDue == null ? null : closedOn?.toIso8601String(),
      statementDueDate: dueDate?.toIso8601String(),
      clearStatement: amount == null,
    ));
    notifyChanged();
  }

}

/// The date of the statement a card's cycle last closed on, as of [asOf]: the
/// card's own statement day in that month once the day has passed, and the
/// month before until then.
///
/// One rule, read by the card page when it decides which statement is current
/// and by the reader when it stores the figure a bank message carried. Two
/// copies of it would let the figure be stored against a statement the page
/// never considers current, which is a feature that looks wired and does
/// nothing.
/// A date stored as text, or null when it is missing or unreadable.
DateTime? _statementDateFor(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

/// Whether two dates are the same calendar day, whatever their times.
bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime cardStatementDateFor(Account acc, DateTime asOf) {
  final day = acc.statementDay;
  final today = DateTime(asOf.year, asOf.month, asOf.day);
  if (day == null) return DateTime(asOf.year, asOf.month, 1);
  final daysInMonth = DateTime(asOf.year, asOf.month + 1, 0).day;
  final thisMonth = DateTime(asOf.year, asOf.month, day.clamp(1, daysInMonth));
  if (!today.isBefore(thisMonth)) return thisMonth;
  final prevYear = asOf.month == 1 ? asOf.year - 1 : asOf.year;
  final prevMonth = asOf.month == 1 ? 12 : asOf.month - 1;
  final prevDays = DateTime(prevYear, prevMonth + 1, 0).day;
  return DateTime(prevYear, prevMonth, day.clamp(1, prevDays));
}

/// One side of a possible transfer: the message, the account it belongs to,
/// the amount and the day it says.
class _Leg {
  _Leg(this.message, this.account, this.amount, this.when);
  final BankMessage message;
  final Account account;
  final double amount;
  final DateTime when;
}

class _PairCandidate {
  _PairCandidate(this.out, this.incoming, this.gap);
  final _Leg out;
  final _Leg incoming;
  final Duration gap;
}

/// Two messages the app reads as one transfer between two of his accounts.
class BankTransferPair {
  const BankTransferPair({
    required this.out,
    required this.incoming,
    required this.from,
    required this.to,
    required this.amount,
    this.probableFee = 0,
  });

  /// Set when the two legs differ by what a fee would be: the pair is
  /// probable, not certain, and it is he who confirms it.
  final double probableFee;

  /// The message that took the money out, and the one that brought it in.
  final BankMessage out;
  final BankMessage incoming;
  final Account from;
  final Account to;
  final double amount;
}
