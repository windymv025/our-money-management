// Internal transfers and their fee (Story 3.9, FR-14): the use cases that
// record, edit, delete and restore a transfer together with its fee
// expense, always in one batch, and the default fee category.

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/attachments/attachment_edit.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/cross_currency.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';
import 'package:our_money/domain/transactions/trash.dart';

export 'package:our_money/domain/transactions/transfer_fee.dart'
    show storedTransferFee, transferFeeId;

/// The fee of a transfer as the record form sends it.
@immutable
final class TransferFeeDraft {
  /// Creates a fee draft.
  const new({required this.amount, required this.categoryId});

  /// The fee, above zero, in the currency of the source.
  final Money amount;

  /// The expense category of the fee.
  final String categoryId;
}

/// What the record form sends to record or edit an internal transfer.
@immutable
final class TransferDraft {
  /// Creates a draft.
  const new({
    required this.amount,
    required this.fromAccountId,
    required this.to,
    required this.occurredOn,
    required this.occurredAt,
    this.note = '',
    this.tags = const [],
    this.fee,
    this.toAmount,
    this.mainCurrency,
    this.rates = const {},
    this.origin = TransactionOrigin.normal,
    this.proposalId,
    this.attachments = AttachmentEdit.none,
  });

  /// The AI proposal this transfer is made from (Story 14.4); set exactly
  /// with `origin` [TransactionOrigin.ai].
  final String? proposalId;

  /// The receipt photos this save attaches and removes (Story 11.4).
  final AttachmentEdit attachments;

  /// Where the transfer comes from: `normal`, or `copy` for a copy of
  /// another one (Story 11.1).
  final TransactionOrigin origin;

  /// What the destination receives, above zero, when its account has another
  /// currency than the source (Story 7.9); `null` when both have the same.
  /// Needs [mainCurrency].
  final Money? toAmount;

  /// The household's main currency; `null` leaves rates out: only transfers
  /// within one currency, with no rate stored.
  final String? mainCurrency;

  /// The household's current rates by currency code, for the sides that are
  /// not the main currency and have no rate of their own in the amounts.
  final Map<String, String> rates;

  /// The amount moved, above zero, in the currency of the source (and of
  /// the destination, unless [toAmount] is set).
  final Money amount;

  /// The source (Nguồn).
  final String fromAccountId;

  /// The destination (Đích): an account ([Owned]), or the private funds of
  /// another member ([PrivateFundOf], Story 6.3), whose real fund their
  /// device pins later.
  final AccountRef to;

  /// The calendar day the user picked.
  final CalendarDay occurredOn;

  /// The moment the user picked, for sorting only (stored in UTC).
  final DateTime occurredAt;

  /// The note as typed; trimmed when recorded.
  final String note;

  /// The tags as typed; trimmed, blanks and repeats dropped when recorded.
  final List<String> tags;

  /// The fee, or `null` when there is none.
  final TransferFeeDraft? fee;
}

/// The default category of a transfer fee for [snapshot]: the first
/// category the expense picker offers ([pickableCategories], parents
/// before their children, in display order) named "Phí" or "Fee" (the
/// default category the household was created with, in its language),
/// without regard to case or surrounding spaces; `null` when there is none
/// (renamed or hidden), so the user picks one.
String? defaultFeeCategoryId(
  LedgerSnapshot snapshot, {
  required bool subcategoriesEnabled,
}) {
  bool isFee(Category category) =>
      _feeCategoryNames.contains(category.name.trim().toLowerCase());
  for (final entry in pickableCategories(
    snapshot,
    CategoryKind.expense,
    subcategoriesEnabled: subcategoriesEnabled,
  )) {
    if (isFee(entry.parent)) return entry.parent.id;
    for (final child in entry.children) {
      if (isFee(child)) return child.id;
    }
  }
  return null;
}

const Set<String> _feeCategoryNames = {'phí', 'fee'};

/// The fee transaction of [transfer] in [snapshot], or `null` when it has
/// none.
Expense? _storedFee(LedgerSnapshot snapshot, Transfer transfer) =>
    storedTransferFee(snapshot, transfer.id);

/// The account [id] when a transfer may use it as one side: a pickable
/// account ([pickableAccount]), or, when editing, the account the side is
/// on now ([kept]) as long as it is not deleted.
Account? _sideAccount(LedgerSnapshot snapshot, String id, AccountRef? kept) {
  final pickable = pickableAccount(snapshot, id);
  if (pickable != null) return pickable;
  if (kept case Owned(:final accountId) when accountId == id) {
    final account = snapshot.account(id);
    if (account != null && account.deletedAt == null) return account;
  }
  return null;
}

/// Checks [draft] against [snapshot]; [before] is the stored transfer when
/// editing, whose sides and fee category stay allowed. Returns the source
/// account, or `null` when the draft is not valid.
///
/// A destination that is another member's private funds ([PrivateFundOf])
/// has no account to check: it must not be the signed-in member's own
/// ([ownMembershipId]), and its currency is the receiving device's to
/// handle (`pinFor`, Story 6.3).
Account? _checkDraft(
  LedgerSnapshot snapshot,
  TransferDraft draft, {
  required String? ownMembershipId,
  Transfer? before,
}) {
  final from = _sideAccount(snapshot, draft.fromAccountId, before?.from);
  if (from == null) return null;
  final amount = draft.amount;
  if (amount.minor <= 0 || amount.currency != from.currency) return null;
  switch (draft.to) {
    case Owned(:final accountId):
      final to = _sideAccount(snapshot, accountId, before?.to);
      if (to == null || from.id == to.id) return null;
      final toAmount = draft.toAmount;
      if (toAmount == null) {
        if (amount.currency != to.currency) return null;
      } else if (draft.mainCurrency == null ||
          toAmount.minor <= 0 ||
          toAmount.currency != to.currency ||
          toAmount.currency == amount.currency) {
        return null;
      }
    case PrivateFundOf(:final membershipId):
      if (membershipId.isEmpty ||
          membershipId == ownMembershipId ||
          draft.toAmount != null) {
        return null;
      }
  }
  final fee = draft.fee;
  if (fee != null) {
    if (fee.amount.minor <= 0 || fee.amount.currency != from.currency) {
      return null;
    }
    final storedCategory = before == null
        ? null
        : _storedFee(snapshot, before)?.categoryId;
    if (!isKeptCategory(snapshot, fee.categoryId, storedCategory) &&
        !isPickableCategory(
          snapshot,
          fee.categoryId,
          TransactionKind.expense,
        )) {
      return null;
    }
  }
  return from;
}

/// The rates and destination amount a transfer stores (Story 7.9).
typedef _StoredRates = ({
  String? fxToMain,
  Money? toAmount,
  String? toFxToMain,
});

/// What [draft] stores for a transfer from [from]: across currencies
/// ([TransferDraft.toAmount]) the destination amount and both rates
/// ([transferRatesOf]); within one currency other than the main one, the rate
/// of the source, [keep] (the rate of a stored transfer) first, then the
/// current one. `null` when a rate is missing. Without
/// [TransferDraft.mainCurrency] nothing is stored.
_StoredRates? _storedRatesOf(
  Account from,
  TransferDraft draft, {
  String? keep,
  String? keepTo,
}) {
  final main = draft.mainCurrency;
  if (main == null) return (fxToMain: null, toAmount: null, toFxToMain: null);
  final toAmount = draft.toAmount;
  if (toAmount != null) {
    final rates = transferRatesOf(
      amount: draft.amount,
      toAmount: toAmount,
      main: main,
      rates: draft.rates,
      keepFxToMain: keep,
      keepToFxToMain: keepTo,
    );
    return rates == null
        ? null
        : (
            fxToMain: rates.fxToMain,
            toAmount: toAmount,
            toFxToMain: rates.toFxToMain,
          );
  }
  if (from.currency == main) {
    return (fxToMain: null, toAmount: null, toFxToMain: null);
  }
  final rate = normalizeRateInput(keep ?? draft.rates[from.currency] ?? '');
  return rate == null
      ? null
      : (fxToMain: rate, toAmount: null, toFxToMain: null);
}

/// The fee expense of [transfer] for [fee]: an expense of the source, on
/// the day and at the moment of the transfer, with no note or tags, at the
/// rate of the source.
Expense _feeExpense(Transfer transfer, TransferFeeDraft fee) =>
    Transaction.expense(
      id: transferFeeId(transfer.id),
      amount: fee.amount,
      fxToMain: transfer.fxToMain,
      occurredOn: transfer.occurredOn,
      occurredAt: transfer.occurredAt,
      account: transfer.from,
      categoryId: fee.categoryId,
      createdBy: '',
      createdAt: transfer.occurredAt,
      updatedBy: '',
      editedAt: transfer.occurredAt,
      origin: TransactionOrigin.fee,
      feeOf: transfer.id,
    ) as Expense;

/// Whether every transaction in [transactions] has a valid shape.
bool _allValid(Iterable<Transaction> transactions) =>
    transactions.every((transaction) => validateTransaction(transaction).isOk);

/// The transaction [id] as the writer stamped it in [batches].
Transaction? _written(List<LedgerBatch> batches, String id) {
  for (final batch in batches) {
    for (final change in batch.changes) {
      if (change is TransactionChange && change.id == id) return change.after;
    }
  }
  return null;
}

/// Records an internal transfer and its fee, if any (the owner and
/// editors; the screen and the rules check the role).
///
/// [InvalidDataFailure], with nothing written, when:
///
/// - a side cannot take new transactions ([pickableAccount]), or both
///   sides are the same account;
/// - the destination is `PrivateFundOf` the signed-in member's own
///   membership (their funds are named by their account, Story 6.3);
/// - the amount is not above zero, or its currency is not the one of both
///   accounts, unless `toAmount` gives what the other currency receives (a
///   transfer to another member's private funds checks the source only);
/// - the fee is not above zero, is in another currency than the source, or
///   its category cannot take a new expense ([isPickableCategory]).
///
/// The fee is an expense of the source with the ID [transferFeeId], `origin`
/// fee and `feeOf` the transfer, written in the same batch as the transfer.
final class RecordTransfer {
  /// Creates the use case writing through [_writer] for the member of
  /// membership [_membershipId]; [newId] makes the IDs of new transfers
  /// (UUID v7 by default).
  const new(this._writer, {this._newId, this._membershipId});

  final LedgerWriter _writer;
  final String Function()? _newId;
  final String? _membershipId;

  /// Records [draft] and returns the transfer as written.
  Future<Result<Transfer, Failure>> call({
    required LedgerSnapshot snapshot,
    required TransferDraft draft,
  }) async {
    final from = _checkDraft(snapshot, draft, ownMembershipId: _membershipId);
    if (from == null) return const Err(InvalidDataFailure());
    final stored = _storedRatesOf(from, draft);
    if (stored == null) return const Err(InvalidDataFailure());
    final occurredAt = draft.occurredAt.toUtc();
    // The writer stamps who and when; these only fill the fields.
    final transfer = Transaction.transfer(
      id: (_newId ?? newId)(),
      amount: draft.amount,
      occurredOn: draft.occurredOn,
      occurredAt: occurredAt,
      from: AccountRef.owned(from.id),
      to: draft.to,
      createdBy: '',
      createdAt: occurredAt,
      updatedBy: '',
      editedAt: occurredAt,
      note: draft.note.trim(),
      tags: normalizeTags(draft.tags),
      fxToMain: stored.fxToMain,
      toAmount: stored.toAmount,
      toFxToMain: stored.toFxToMain,
      origin: draft.origin,
      proposalId: draft.proposalId,
    ) as Transfer;
    final fee = draft.fee;
    final feeExpense = fee == null ? null : _feeExpense(transfer, fee);
    if (!_allValid([transfer, ?feeExpense])) {
      return const Err(InvalidDataFailure());
    }
    // One operation is one batch: a transfer and its fee never part.
    final result = await _writer.write([
      LedgerOperation(
        TransactionChange.create(transfer),
        companions: [
          if (feeExpense != null) TransactionChange.create(feeExpense),
          ...attachmentChangesOf(snapshot, transfer.id, draft.attachments),
        ],
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(
        (_written(value, transfer.id) as Transfer?) ?? transfer,
      ),
    };
  }
}

/// Edits the stored transfer `before` into a draft, its fee following in
/// the same batch: a live fee is updated (the new source, day, moment,
/// amount and category) or deleted when the draft has none; a fee is
/// created when the transfer has none, or only a fee an earlier edit
/// removed. Its ID is fixed (AD-7), so creating it writes over the deleted
/// fee, or over a fee another device added meanwhile; the rules take such a
/// create like an update (epic 3 retro, B2). The writer gives a fee created
/// this way an edit history entry (B1, B6).
///
/// [InvalidDataFailure], with nothing written, for the cases of
/// [RecordTransfer] (the sides and the fee category the transfer has now
/// stay allowed even when they could not be picked any more, as long as
/// the account is not deleted), when `before` is deleted, or when
/// [zoneEditOf] refuses the edit for the signed-in user: among others
/// another own fund behind its `pf:` side, a `pf:` side added or dropped in
/// the shared book, a move of a transfer someone else created, or a change
/// of a side that is another member's fund: a destination
/// `PrivateFundOf(m)` stays exactly that (Story 6.3).
///
/// An edit that moves the transfer between the shared book and the user's
/// private zone ([ZoneEdit.move], Story 6.5) is written as a move
/// ([TransactionChange.move], over a tombstone when the snapshot names the
/// ID in `movedTransactionIds`), in one batch with its fee, which moves too
/// when its zone changes with the source, and, into the shared book with
/// an own side, the transfer side of that side ([moveSideChangeOf]). A
/// transfer side left from an earlier stay in the shared book stays as it
/// is.
final class UpdateTransfer {
  /// Creates the use case writing through [_writer] for the signed-in user
  /// [_uid] holding membership [_membershipId] (when known; without [_uid],
  /// no edit moves a transfer).
  const new(this._writer, {this._membershipId, this._uid});

  final LedgerWriter _writer;
  final String? _membershipId;
  final String? _uid;

  /// Edits [before] into [draft] and returns the transfer as written.
  Future<Result<Transfer, Failure>> call({
    required LedgerSnapshot snapshot,
    required Transfer before,
    required TransferDraft draft,
    String? via,
  }) async {
    final String? toAccountId;
    switch ((before.to, draft.to)) {
      case (PrivateFundOf(), final to) when to != before.to:
        return const Err(InvalidDataFailure());
      case (PrivateFundOf(), _):
        toAccountId = null;
      case (_, Owned(:final accountId)):
        toAccountId = accountId;
      case (_, PrivateFundOf()):
        return const Err(InvalidDataFailure());
    }
    if (before.deletedAt != null) return const Err(InvalidDataFailure());
    final zoneEdit = zoneEditOf(
      snapshot,
      before,
      uid: _uid,
      accountId: draft.fromAccountId,
      toAccountId: toAccountId,
    );
    if (zoneEdit == ZoneEdit.refused) return const Err(InvalidDataFailure());
    final from = _checkDraft(
      snapshot,
      draft,
      ownMembershipId: _membershipId,
      before: before,
    );
    if (from == null) return const Err(InvalidDataFailure());
    final occurredAt = draft.occurredAt.toUtc();
    // A rate stays only for an amount still in the currency it was for.
    final sameCurrency = draft.amount.currency == before.amount.currency;
    final rates = _storedRatesOf(
      from,
      draft,
      keep: sameCurrency ? before.fxToMain : null,
      keepTo:
          sameCurrency && draft.toAmount?.currency == before.toAmount?.currency
          ? before.toFxToMain
          : null,
    );
    if (rates == null) return const Err(InvalidDataFailure());
    final legacy = draft.mainCurrency == null;
    final after = before.copyWith(
      amount: draft.amount,
      fxToMain: legacy
          ? (sameCurrency ? before.fxToMain : null)
          : rates.fxToMain,
      occurredOn: draft.occurredOn,
      occurredAt: occurredAt,
      from: _keptOrOwned(before.from, from.id),
      to: toAccountId == null
          ? before.to
          : _keptOrOwned(before.to, toAccountId),
      note: draft.note.trim(),
      tags: normalizeTags(draft.tags),
      toAmount: rates.toAmount,
      toFxToMain: rates.toFxToMain,
    );
    final stored = _storedFee(snapshot, before);
    final fee = draft.fee;
    final TransactionChange? feeChange;
    if (stored == null || stored.deletedAt != null) {
      feeChange = fee == null
          ? null
          : TransactionChange.create(_feeExpense(after, fee));
    } else if (fee == null) {
      feeChange = TransactionChange.delete(stored, via: via);
    } else {
      final feeAfter = stored.copyWith(
        amount: fee.amount,
        fxToMain: legacy
            ? (fee.amount.currency == stored.amount.currency
                  ? stored.fxToMain
                  : null)
            : after.fxToMain,
        categoryId: fee.categoryId,
        account: after.from,
        occurredOn: after.occurredOn,
        occurredAt: after.occurredAt,
      );
      // The fee is stored by its account, the source: it moves when the
      // source goes between the shared book and an own private fund.
      feeChange =
          inOwnPrivateZone(snapshot, stored) !=
              inOwnPrivateZone(snapshot, feeAfter)
          ? TransactionChange.move(
              before: stored,
              after: feeAfter,
              overTombstone: snapshot.movedTransactionIds.contains(stored.id),
            )
          : TransactionChange.update(before: stored, after: feeAfter, via: via);
    }
    if (!_allValid([after, ?feeChange?.after])) {
      return const Err(InvalidDataFailure());
    }
    final moves = zoneEdit == ZoneEdit.move;
    final sideChange = moves && !inOwnPrivateZone(snapshot, after)
        ? moveSideChangeOf(snapshot, after)
        : null;
    final result = await _writer.write([
      LedgerOperation(
        moves
            ? TransactionChange.move(
                before: before,
                after: after,
                overTombstone: snapshot.movedTransactionIds.contains(after.id),
              )
            : TransactionChange.update(before: before, after: after, via: via),
        companions: [
          ?feeChange,
          ?sideChange,
          ...attachmentChangesOf(
            snapshot,
            after.id,
            draft.attachments,
            moves: moves,
          ),
        ],
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok((_written(value, after.id) as Transfer?) ?? after),
    };
  }

  /// [kept] when it is the account [id], otherwise [id] as an owned side.
  static AccountRef _keptOrOwned(AccountRef kept, String id) =>
      kept is Owned && kept.accountId == id ? kept : AccountRef.owned(id);
}

/// Soft-deletes a stored transfer and its live fee in one batch.
///
/// [InvalidDataFailure], with nothing written, when the transfer is
/// already deleted.
final class DeleteTransfer {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes [transfer] (as stored) and its fee.
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required Transfer transfer,
    String? via,
  }) async {
    if (transfer.deletedAt != null) return const Err(InvalidDataFailure());
    final fee = _storedFee(snapshot, transfer);
    final result = await _writer.write([
      LedgerOperation(
        TransactionChange.delete(transfer, via: via),
        companions: [
          if (fee != null && fee.deletedAt == null)
            TransactionChange.delete(fee, via: via),
        ],
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }
}

/// Restores a deleted transfer in one batch with its fee, when the fee was
/// deleted together with it (the same `deletedAt`: the writer stamps one
/// for a whole batch). A fee dropped by an earlier edit stays deleted.
///
/// [InvalidDataFailure], with nothing written, when the transfer is not
/// deleted, or its restore window is over at `now` ([canRestore]).
final class RestoreTransfer {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Restores [transfer] (as stored) and its fee.
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required Transfer transfer,
    required DateTime now,
  }) async {
    final deletedAt = transfer.deletedAt;
    if (deletedAt == null || !canRestore(transfer, now)) {
      return const Err(InvalidDataFailure());
    }
    final fee = _storedFee(snapshot, transfer);
    final result = await _writer.write([
      LedgerOperation(
        TransactionChange.restore(transfer),
        companions: [
          if (fee != null && fee.deletedAt == deletedAt)
            TransactionChange.restore(fee),
        ],
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }
}
