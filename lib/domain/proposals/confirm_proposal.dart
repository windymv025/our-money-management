// Confirming a proposal from an AI (Story 14.4, AD-26): the use case behind
// the Xác nhận button of S42. It checks the proposal against the ledger
// again, writes through the transaction use cases (and so `LedgerWriter`),
// then marks the proposal `confirmed`.

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/proposal_card.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

/// The `via` an edit or delete confirmed from an AI proposal carries in the
/// edit history.
const String viaAi = 'ai';

/// Confirms a proposal: the member who confirms is the creator of the
/// transaction, and the one the edit history names.
///
/// Fails, with nothing written, with:
///
/// - [InvalidDataFailure] when the card is blocked ([ProposalCard.block]) or
///   the values cannot be written;
/// - [ConflictFailure] when the target was edited since the proposal
///   ([ProposalCard.changedSince]) and the member has not reviewed it.
///
/// A new transaction is made once per proposal: when the ledger already has
/// a transaction with this `proposal_id` (an earlier confirmation wrote it
/// but failed to mark the proposal), only the marking is repeated.
final class ConfirmProposal {
  /// Creates the use case. It writes through [_useCases] for the member
  /// [_uid] holding membership [_membershipId] of [_householdId].
  const new(
    this._useCases,
    this._repository, {
    required this._householdId,
    required this._membershipId,
    required this._uid,
  });

  final TransactionUseCases _useCases;
  final ProposalRepository _repository;
  final String _householdId;
  final String _membershipId;
  final String _uid;

  /// Confirms [proposal] with [values] (what the card shows, as the member
  /// edited it; the proposal's own when `null`).
  ///
  /// [now] gives the time of day of a proposal without one;
  /// [mainCurrency] and [rates] are the household's, for the rate of an
  /// account in another currency.
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required AiProposal proposal,
    required bool canRecord,
    required DateTime now,
    ProposalValues? values,
    bool reviewed = false,
    String? mainCurrency,
    Map<String, String> rates = const {},
  }) async {
    // The rules refuse to resolve an expired proposal: write nothing.
    if (proposal.isExpiredAt(now)) return const Err(ConflictFailure());
    // Written by an earlier confirmation that failed to mark it: only the
    // marking is left, even when an account or category is gone since.
    if (proposal.action == ProposalAction.create &&
        snapshot.transactions.any((tx) => tx.proposalId == proposal.id)) {
      final marked = await _repository.markConfirmed(
        _householdId,
        _membershipId,
        proposal.id,
      );
      return marked;
    }
    final card = buildProposalCard(
      proposal,
      snapshot,
      uid: _uid,
      canRecord: canRecord,
    );
    if (card.block != null) return const Err(InvalidDataFailure());
    if (card.changedSince && !reviewed) return const Err(ConflictFailure());
    final written = switch (proposal.action) {
      ProposalAction.create => await _create(
        snapshot,
        proposal,
        values ?? card.values,
        now: now,
        mainCurrency: mainCurrency,
        rates: rates,
      ),
      ProposalAction.edit => await _edit(
        snapshot,
        proposal,
        values ?? card.values,
        now: now,
        mainCurrency: mainCurrency,
        rates: rates,
      ),
      ProposalAction.delete => await _delete(snapshot, proposal),
    };
    if (written case Err(:final error)) return Err(error);
    final marked = await _repository.markConfirmed(
      _householdId,
      _membershipId,
      proposal.id,
    );
    return marked;
  }

  Future<Result<void, Failure>> _create(
    LedgerSnapshot snapshot,
    AiProposal proposal,
    ProposalValues? values, {
    required DateTime now,
    required String? mainCurrency,
    required Map<String, String> rates,
  }) async {
    if (snapshot.transactions.any((tx) => tx.proposalId == proposal.id)) {
      return const Ok(null);
    }
    if (values == null || _invalid(values)) {
      return const Err(InvalidDataFailure());
    }
    final occurredAt = occurredAtOf(values, now);
    if (values.kind == TransactionKind.transfer) {
      final to = values.toAccountId;
      if (to == null) return const Err(InvalidDataFailure());
      final result = await _useCases.recordTransfer(
        snapshot: snapshot,
        draft: TransferDraft(
          amount: values.money,
          fromAccountId: values.accountId,
          to: AccountRef.owned(to),
          occurredOn: values.occurredOn,
          occurredAt: occurredAt,
          note: values.note,
          mainCurrency: mainCurrency,
          rates: rates,
          origin: TransactionOrigin.ai,
          proposalId: proposal.id,
        ),
      );
      return _done(result);
    }
    final category = values.categoryId;
    if (category == null) return const Err(InvalidDataFailure());
    final result = await _useCases.record(
      snapshot: snapshot,
      draft: TransactionDraft(
        kind: values.kind,
        amount: values.money,
        categoryId: category,
        accountId: values.accountId,
        occurredOn: values.occurredOn,
        occurredAt: occurredAt,
        note: values.note,
        mainCurrency: mainCurrency,
        rates: rates,
        origin: TransactionOrigin.ai,
        proposalId: proposal.id,
      ),
    );
    return _done(result);
  }

  Future<Result<void, Failure>> _edit(
    LedgerSnapshot snapshot,
    AiProposal proposal,
    ProposalValues? values, {
    required DateTime now,
    required String? mainCurrency,
    required Map<String, String> rates,
  }) async {
    final targetId = proposal.targetId;
    final before = targetId == null ? null : snapshot.transaction(targetId);
    if (before == null || values == null || _invalid(values)) {
      return const Err(InvalidDataFailure());
    }
    final occurredAt = occurredAtOf(values, now);
    if (before is Transfer) {
      final to = values.toAccountId;
      if (to == null) return const Err(InvalidDataFailure());
      final fee = storedTransferFee(snapshot, before.id);
      final result = await _useCases.updateTransfer(
        snapshot: snapshot,
        before: before,
        via: viaAi,
        draft: TransferDraft(
          amount: values.money,
          fromAccountId: values.accountId,
          to: to == sideIdOf(before.to) ? before.to : AccountRef.owned(to),
          occurredOn: values.occurredOn,
          occurredAt: occurredAt,
          note: values.note,
          tags: before.tags,
          mainCurrency: mainCurrency,
          rates: rates,
          fee: fee == null || fee.deletedAt != null
              ? null
              : TransferFeeDraft(
                  amount: fee.amount,
                  categoryId: fee.categoryId,
                ),
        ),
      );
      return _done(result);
    }
    final category = values.categoryId;
    if (category == null) return const Err(InvalidDataFailure());
    final result = await _useCases.update(
      snapshot: snapshot,
      before: before,
      via: viaAi,
      draft: TransactionDraft(
        kind: values.kind,
        amount: values.money,
        categoryId: category,
        accountId: values.accountId,
        occurredOn: values.occurredOn,
        occurredAt: occurredAt,
        note: values.note,
        tags: before.tags,
        mainCurrency: mainCurrency,
        rates: rates,
        eventId: switch (before) {
          Income(:final eventId) || Expense(:final eventId) => eventId,
          Transfer() => null,
        },
      ),
    );
    return _done(result);
  }

  Future<Result<void, Failure>> _delete(
    LedgerSnapshot snapshot,
    AiProposal proposal,
  ) {
    final targetId = proposal.targetId;
    final target = targetId == null ? null : snapshot.transaction(targetId);
    if (target == null) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    if (target is Transfer) {
      return _useCases.deleteTransfer(
        snapshot: snapshot,
        transfer: target,
        via: viaAi,
      );
    }
    return _useCases.delete(
      snapshot: snapshot,
      transaction: target,
      via: viaAi,
    );
  }

  /// Whether [values] cannot be written: zero, or a transfer that is not
  /// above zero. The use cases check the accounts, the category and the
  /// currency.
  static bool _invalid(ProposalValues values) =>
      values.amount == 0 ||
      (values.kind == TransactionKind.transfer && values.amount < 0);

  static Result<void, Failure> _done(Result<Object?, Failure> result) =>
      switch (result) {
        Err(:final error) => Err(error),
        Ok() => const Ok(null),
      };
}

/// The moment of [values] for sorting: its day with its time, or with the
/// time of day of [now] when it has none, as the record form does (S11).
DateTime occurredAtOf(ProposalValues values, DateTime now) {
  final time = values.occurredTime;
  final local = now.toLocal();
  var hour = local.hour;
  var minute = local.minute;
  if (time != null) {
    hour = int.parse(time.substring(0, 2));
    minute = int.parse(time.substring(3, 5));
  }
  final day = values.occurredOn;
  return DateTime(day.year, day.month, day.day, hour, minute).toUtc();
}

/// Parses [text] as an amount of [currency] in the minor unit: digits and
/// at most one `.` with as many decimals as the currency has, with an
/// optional leading `-`. `null` when it is not one.
int? parseAmountMinor(String text, String currency) {
  final trimmed = text.trim();
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch(trimmed);
  if (match == null) return null;
  final digits = minorDigitsOf(currency);
  final fraction = match.group(3) ?? '';
  if (fraction.length > digits) return null;
  final whole = int.tryParse(match.group(2)!);
  if (whole == null) return null;
  var unit = 1;
  for (var i = 0; i < digits; i++) {
    unit *= 10;
  }
  // 2^53 - 1: what JavaScript (the web build) holds exactly.
  if (whole > (9007199254740991 ~/ unit) - 1) return null;
  final padded = fraction.padRight(digits, '0');
  final minor = whole * unit + (digits == 0 ? 0 : int.parse(padded));
  return match.group(1) == '-' ? -minor : minor;
}
