// Bulk edit and bulk delete of transactions (Story 11.2, FR-14): picks what
// a change does to each selected transaction, "change N, skip M (reason)",
// and writes it in one go through the `LedgerWriter`, one `LedgerOperation`
// per transaction (the writer adds the edit history and splits the batches).

import 'package:meta/meta.dart';
import 'package:our_money/domain/attachments/attachment_edit.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';

/// How many transactions a bulk change may touch while the device is
/// offline; above it the change needs the network.
const int bulkOfflineLimit = 100;

/// Whether a bulk change of [count] transactions needs the network.
bool bulkNeedsNetwork(int count) => count > bulkOfflineLimit;

/// Why a bulk change leaves a transaction as it is.
enum BulkSkipReason {
  /// It is gone, deleted, or not a row of the book (a transfer fee).
  unavailable,

  /// One of its sides is another member's private fund.
  privateFund,

  /// It belongs to an installment plan, which holds its date and card.
  installment,

  /// A transfer has no category and no single account.
  transfer,

  /// The category is not of the kind of the transaction.
  kindMismatch,

  /// The account is in another currency than the transaction.
  currency,

  /// The edit would move it where the editor may not move it.
  zone,

  /// It already has the new value.
  unchanged,

  /// The value cannot be used (for example an account that is hidden).
  invalidValue,
}

/// What a bulk edit changes in every transaction it can.
@immutable
sealed class BulkChange {
  const new();
}

/// Sets the day (`occurredOn`); the time of day stays.
final class BulkDate extends BulkChange {
  /// Creates the change to [day].
  const new(this.day);

  /// The new day.
  final CalendarDay day;
}

/// Replaces the note.
final class BulkNote extends BulkChange {
  /// Creates the change to [text].
  const new(this.text);

  /// The new note; trimmed when written.
  final String text;
}

/// Moves income and expenses to an account.
final class BulkAccount extends BulkChange {
  /// Creates the change to [accountId].
  const new(this.accountId);

  /// The new account.
  final String accountId;
}

/// Files income and expenses under a category.
final class BulkCategory extends BulkChange {
  /// Creates the change to [categoryId].
  const new(this.categoryId);

  /// The new category.
  final String categoryId;
}

/// Replaces the tags.
final class BulkTags extends BulkChange {
  /// Creates the change to [tags].
  const new(this.tags);

  /// The new tags; normalized when written.
  final List<String> tags;
}

/// One transaction a bulk change leaves as it is, and why.
@immutable
final class BulkSkip {
  /// Creates a skip.
  const new(this.id, this.reason);

  /// The ID of the transaction.
  final String id;

  /// Why.
  final BulkSkipReason reason;

  @override
  bool operator ==(Object other) =>
      other is BulkSkip && other.id == id && other.reason == reason;

  @override
  int get hashCode => Object.hash(id, reason);

  @override
  String toString() => 'BulkSkip($id, ${reason.name})';
}

/// What a bulk change does: the transactions it changes ([appliedIds], one
/// [operations] entry each) and the ones it leaves ([skipped]).
@immutable
final class BulkPlan {
  /// Creates a plan.
  const new({
    required this.appliedIds,
    required this.operations,
    required this.skipped,
  });

  /// The IDs of the transactions the change touches.
  final List<String> appliedIds;

  /// The writes, in the order of [appliedIds].
  final List<LedgerOperation> operations;

  /// The transactions it leaves, with the reason.
  final List<BulkSkip> skipped;

  /// How many transactions it changes.
  int get changedCount => appliedIds.length;

  /// How many transactions it leaves.
  int get skippedCount => skipped.length;

  /// The reasons of [skipped], each once, in the order they first come.
  List<BulkSkipReason> get skipReasons => [
    ...{for (final skip in skipped) skip.reason},
  ];
}

/// Why user [uid] cannot bulk-edit or bulk-delete [transaction] whatever the
/// change is, or `null` when they can: it has a side on another member's
/// private fund ([canChangeTransaction]).
BulkSkipReason? bulkBlockOf(Transaction transaction, String uid) =>
    canChangeTransaction(transaction, uid) ? null : BulkSkipReason.privateFund;

/// What [change] does to each of the transactions [ids] of [snapshot], for
/// the signed-in user [uid]. Nothing is written.
///
/// - Every change skips a transaction that is gone or deleted
///   ([BulkSkipReason.unavailable]), has another member's private fund
///   ([BulkSkipReason.privateFund]), or already has the value
///   ([BulkSkipReason.unchanged]).
/// - [BulkDate] and [BulkAccount] skip an installment transaction; a date
///   change of a transfer moves its live fee to the same day.
/// - [BulkAccount] changes only income and expenses, on an account that
///   takes new transactions ([pickableAccount]) in their currency, and
///   moves one between the shared book and the user's private zone only
///   where [zoneEditOf] allows it.
/// - [BulkCategory] changes only income and expenses, and only to a category
///   of their kind ([isPickableCategory]).
BulkPlan planBulkEdit({
  required LedgerSnapshot snapshot,
  required Iterable<String> ids,
  required BulkChange change,
  required String? uid,
}) {
  final applied = <String>[];
  final operations = <LedgerOperation>[];
  final skipped = <BulkSkip>[];
  for (final id in ids) {
    final stored = snapshot.transaction(id);
    final reason = _unusable(stored, uid);
    if (reason != null) {
      skipped.add(BulkSkip(id, reason));
      continue;
    }
    final result = _editOf(snapshot, stored!, change, uid);
    switch (result) {
      case Ok(:final value):
        applied.add(id);
        operations.add(value);
      case Err(:final error):
        skipped.add(BulkSkip(id, error));
    }
  }
  return BulkPlan(
    appliedIds: applied,
    operations: operations,
    skipped: skipped,
  );
}

/// What deleting the transactions [ids] of [snapshot] does for [uid]: each
/// live one (a transfer with its live fee) is soft-deleted, the others are
/// skipped like in [planBulkEdit].
BulkPlan planBulkDelete({
  required LedgerSnapshot snapshot,
  required Iterable<String> ids,
  required String? uid,
}) {
  final applied = <String>[];
  final operations = <LedgerOperation>[];
  final skipped = <BulkSkip>[];
  for (final id in ids) {
    final stored = snapshot.transaction(id);
    final reason = _unusable(stored, uid);
    if (reason != null) {
      skipped.add(BulkSkip(id, reason));
      continue;
    }
    applied.add(id);
    final fee = stored is Transfer ? storedTransferFee(snapshot, id) : null;
    operations.add(
      LedgerOperation(
        TransactionChange.delete(stored!),
        companions: [
          if (fee != null && fee.deletedAt == null)
            TransactionChange.delete(fee),
        ],
      ),
    );
  }
  return BulkPlan(
    appliedIds: applied,
    operations: operations,
    skipped: skipped,
  );
}

/// Why [stored] is out of every bulk change, or `null`.
BulkSkipReason? _unusable(Transaction? stored, String? uid) {
  if (stored == null ||
      stored.deletedAt != null ||
      (stored is Expense && stored.feeOf != null)) {
    return BulkSkipReason.unavailable;
  }
  if (uid == null) return BulkSkipReason.privateFund;
  return bulkBlockOf(stored, uid);
}

Result<LedgerOperation, BulkSkipReason> _editOf(
  LedgerSnapshot snapshot,
  Transaction before,
  BulkChange change,
  String? uid,
) {
  switch (change) {
    case BulkDate(:final day):
      if (snapshot.planOfTransaction(before.id) != null) {
        return const Err(BulkSkipReason.installment);
      }
      if (before.occurredOn == day) return const Err(BulkSkipReason.unchanged);
      final local = before.occurredAt.toLocal();
      final moment = DateTime(
        day.year,
        day.month,
        day.day,
        local.hour,
        local.minute,
        local.second,
        local.millisecond,
      ).toUtc();
      final after = _withDay(before, day, moment);
      var companions = const <LedgerChange>[];
      if (before is Transfer) {
        final fee = storedTransferFee(snapshot, before.id);
        if (fee != null && fee.deletedAt == null) {
          companions = [
            TransactionChange.update(
              before: fee,
              after: fee.copyWith(occurredOn: day, occurredAt: moment),
            ),
          ];
        }
      }
      return _valid(
        after,
        LedgerOperation(
          TransactionChange.update(before: before, after: after),
          companions: companions,
        ),
      );
    case BulkNote(:final text):
      final note = text.trim();
      if (before.note == note) return const Err(BulkSkipReason.unchanged);
      return _update(before, _withNote(before, note));
    case BulkTags(:final tags):
      final normalized = normalizeTags(tags);
      if (_sameList(before.tags, normalized)) {
        return const Err(BulkSkipReason.unchanged);
      }
      return _update(before, _withTags(before, normalized));
    case BulkCategory(:final categoryId):
      switch (before) {
        case Transfer():
          return const Err(BulkSkipReason.transfer);
        case Income(categoryId: final current) ||
            Expense(categoryId: final current):
          if (!isPickableCategory(snapshot, categoryId, before.kind)) {
            return const Err(BulkSkipReason.kindMismatch);
          }
          if (current == categoryId) {
            return const Err(BulkSkipReason.unchanged);
          }
          return _update(before, switch (before) {
            Income() => before.copyWith(categoryId: categoryId),
            Expense() => before.copyWith(categoryId: categoryId),
            Transfer() => before,
          });
      }
    case BulkAccount(:final accountId):
      final AccountRef current;
      switch (before) {
        case Transfer():
          return const Err(BulkSkipReason.transfer);
        case Income(:final account) || Expense(:final account):
          current = account;
      }
      if (snapshot.planOfTransaction(before.id) != null) {
        return const Err(BulkSkipReason.installment);
      }
      final account = pickableAccount(snapshot, accountId);
      if (account == null) return const Err(BulkSkipReason.invalidValue);
      if (account.currency != before.amount.currency) {
        return const Err(BulkSkipReason.currency);
      }
      if (current is Owned && current.accountId == accountId) {
        return const Err(BulkSkipReason.unchanged);
      }
      final zone = zoneEditOf(snapshot, before, uid: uid, accountId: accountId);
      if (zone == ZoneEdit.refused) return const Err(BulkSkipReason.zone);
      final ref = AccountRef.owned(accountId);
      final after = switch (before) {
        Income() => before.copyWith(account: ref),
        Expense() => before.copyWith(account: ref),
        Transfer() => before,
      };
      final transactionChange = zone == ZoneEdit.move
          ? TransactionChange.move(
              before: before,
              after: after,
              overTombstone: snapshot.movedTransactionIds.contains(before.id),
            )
          : TransactionChange.update(before: before, after: after);
      return _valid(
        after,
        LedgerOperation(
          transactionChange,
          // A move takes the photos along (AD-22, Story 11.4).
          companions: zone == ZoneEdit.move
              ? attachmentChangesOf(
                  snapshot,
                  before.id,
                  AttachmentEdit.none,
                  moves: true,
                )
              : const [],
        ),
      );
  }
}

Result<LedgerOperation, BulkSkipReason> _update(
  Transaction before,
  Transaction after,
) => _valid(
  after,
  LedgerOperation(TransactionChange.update(before: before, after: after)),
);

Result<LedgerOperation, BulkSkipReason> _valid(
  Transaction after,
  LedgerOperation operation,
) => validateTransaction(after).isErr
    ? const Err(BulkSkipReason.invalidValue)
    : Ok(operation);

Transaction _withDay(Transaction before, CalendarDay day, DateTime moment) =>
    switch (before) {
      Income() => before.copyWith(occurredOn: day, occurredAt: moment),
      Expense() => before.copyWith(occurredOn: day, occurredAt: moment),
      Transfer() => before.copyWith(occurredOn: day, occurredAt: moment),
    };

Transaction _withNote(Transaction before, String note) => switch (before) {
  Income() => before.copyWith(note: note),
  Expense() => before.copyWith(note: note),
  Transfer() => before.copyWith(note: note),
};

Transaction _withTags(Transaction before, List<String> tags) =>
    switch (before) {
      Income() => before.copyWith(tags: tags),
      Expense() => before.copyWith(tags: tags),
      Transfer() => before.copyWith(tags: tags),
    };

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Writes bulk changes (Story 11.2): the transactions a [BulkPlan] changes
/// in one write through the `LedgerWriter`, each with its own edit history
/// entry; the writer splits them into batches that fit the rules. The
/// batches are committed one by one, so a refusal of a later batch leaves the
/// earlier ones written; the result then reports the failure.
final class BulkEditTransactions {
  /// Creates the use case writing through [_writer] for the signed-in user
  /// [_uid] (when known; without it every transaction is skipped).
  const new(this._writer, {this._uid});

  final LedgerWriter _writer;
  final String? _uid;

  /// Applies [change] to the transactions [ids] of [snapshot]; returns the
  /// plan that was written.
  Future<Result<BulkPlan, Failure>> edit({
    required LedgerSnapshot snapshot,
    required Iterable<String> ids,
    required BulkChange change,
  }) => _write(
    planBulkEdit(snapshot: snapshot, ids: ids, change: change, uid: _uid),
  );

  /// Soft-deletes the transactions [ids] of [snapshot] (a transfer with its
  /// fee); they go to the trash. Returns the plan that was written.
  Future<Result<BulkPlan, Failure>> delete({
    required LedgerSnapshot snapshot,
    required Iterable<String> ids,
  }) => _write(planBulkDelete(snapshot: snapshot, ids: ids, uid: _uid));

  Future<Result<BulkPlan, Failure>> _write(BulkPlan plan) async {
    if (plan.operations.isEmpty) return Ok(plan);
    final result = await _writer.write(plan.operations);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => Ok(plan),
    };
  }
}
