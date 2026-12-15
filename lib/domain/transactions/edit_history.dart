// The edit history of a transaction (Lịch sử sửa, FR-15, AD-8, Story
// 3.12): one entry per update, delete or restore, written by
// `LedgerWriter` in the batch of that write, one per move between the
// shared book and a private zone (Story 6.5), plus the losing versions the
// outbox keeps (`rejected_version`). Read from the ledger, never stored
// here.

import 'package:meta/meta.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// One entry of the edit history of a transaction (AD-8).
@immutable
final class HistoryEntry {
  /// Creates an entry.
  const new({
    required this.id,
    required this.transactionId,
    required this.op,
    required this.after,
    required this.editedBy,
    required this.editedAt,
    this.before,
    this.via,
    this.rejectedVersion = false,
  });

  /// The entry ID: `companionId(transactionId, 'history:{write_id}')`, or
  /// `companionId(transactionId, 'rejected:{write_id}')` for a losing
  /// version.
  final String id;

  /// The transaction the entry is about.
  final String transactionId;

  /// What the write did to the transaction: update, delete or restore; for
  /// a move into the zone of the entry (Story 6.5), `create` or `move_in`
  /// (see [isMove]); `create` also for a fee an edit of its transfer added.
  final WriteOp op;

  /// Whether the entry is a move of the transaction into the zone of the
  /// entry (Story 6.5) that shows where it came from: a `create` or
  /// `move_in` entry with [before]. A move into the shared book has no
  /// [before] (what was private stays private) and reads as a creation.
  bool get isMove =>
      before != null && (op == WriteOp.create || op == WriteOp.moveIn);

  /// The transaction before the write, or `null` when unknown.
  final Transaction? before;

  /// The transaction after the write.
  final Transaction after;

  /// What asked for the write when it was not the member themselves: `ai`
  /// for a confirmed AI proposal (Story 14.4); `null` otherwise.
  final String? via;

  /// The uid of the member who made the write (`created_by` of the entry).
  final String editedBy;

  /// The device time of the write (`created_at` of the entry), UTC.
  final DateTime editedAt;

  /// Whether this is a version the server did not keep: an older edit the
  /// outbox wrote back to the history once it was refused (AD-20).
  final bool rejectedVersion;

  @override
  bool operator ==(Object other) =>
      other is HistoryEntry &&
      other.id == id &&
      other.transactionId == transactionId &&
      other.op == op &&
      other.before == before &&
      other.after == after &&
      other.editedBy == editedBy &&
      other.editedAt == editedAt &&
      other.via == via &&
      other.rejectedVersion == rejectedVersion;

  @override
  int get hashCode => Object.hash(
    id,
    transactionId,
    op,
    before,
    after,
    editedBy,
    editedAt,
    via,
    rejectedVersion,
  );

  @override
  String toString() => 'HistoryEntry(${op.wireName}, $id)';
}

/// The history of transaction [transactionId] in [snapshot]: its own
/// entries and those of its fee (an expense whose `feeOf` is
/// [transactionId]), latest first (`editedAt`, then `id`, both
/// descending). Creating a transaction writes no entry; a move into
/// another zone writes one there (`create` or `move_in`, Story 6.5).
List<HistoryEntry> transactionHistory(
  LedgerSnapshot snapshot,
  String transactionId,
) {
  final entries = [
    for (final entry in snapshot.history)
      if (entry.transactionId == transactionId ||
          _feeOf(entry) == transactionId)
        entry,
  ];
  return entries..sort((a, b) {
    final byTime = b.editedAt.compareTo(a.editedAt);
    return byTime != 0 ? byTime : b.id.compareTo(a.id);
  });
}

String? _feeOf(HistoryEntry entry) => switch (entry.after) {
  Expense(:final feeOf) => feeOf,
  _ => switch (entry.before) {
    Expense(:final feeOf) => feeOf,
    _ => null,
  },
};

/// A field of a transaction the edit history compares.
enum HistoryField {
  /// The amount, with its currency.
  amount,

  /// What the destination of a transfer receives in another currency.
  toAmount,

  /// The category of an income or an expense.
  category,

  /// The account of an income or an expense, the source of a transfer.
  account,

  /// The destination of a transfer.
  destination,

  /// The day (`occurredOn`) and the time (`occurredAt`).
  date,

  /// The note.
  note,

  /// The tags.
  tags,
}

/// One field an edit changed: its [field], read from [before] and
/// [after].
@immutable
final class HistoryFieldChange {
  /// Creates the change of [field] from [before] to [after].
  const new({required this.field, required this.before, required this.after});

  /// The field that changed.
  final HistoryField field;

  /// The transaction before the edit.
  final Transaction before;

  /// The transaction after the edit.
  final Transaction after;

  @override
  bool operator ==(Object other) =>
      other is HistoryFieldChange &&
      other.field == field &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(field, before, after);

  @override
  String toString() => 'HistoryFieldChange(${field.name})';
}

/// The fields [entry] changed, in the order of [HistoryField]: only for an
/// update (a losing version included) or a move ([HistoryEntry.isMove])
/// whose `before` is known; a delete or a restore changes no field. A
/// field that did not change is left out.
List<HistoryFieldChange> historyChanges(HistoryEntry entry) {
  final before = entry.before;
  if (before == null || (entry.op != WriteOp.update && !entry.isMove)) {
    return const [];
  }
  final after = entry.after;
  bool differs(HistoryField field) => switch (field) {
    HistoryField.amount => before.amount != after.amount,
    HistoryField.toAmount => _toAmountOf(before) != _toAmountOf(after),
    HistoryField.category => _categoryOf(before) != _categoryOf(after),
    HistoryField.account => _accountOf(before) != _accountOf(after),
    HistoryField.destination => _destinationOf(before) != _destinationOf(after),
    HistoryField.date =>
      before.occurredOn != after.occurredOn ||
          !before.occurredAt.isAtSameMomentAs(after.occurredAt),
    HistoryField.note => before.note.trim() != after.note.trim(),
    HistoryField.tags => !_sameTags(before.tags, after.tags),
  };
  return [
    for (final field in HistoryField.values)
      if (differs(field))
        HistoryFieldChange(field: field, before: before, after: after),
  ];
}

Object? _toAmountOf(Transaction transaction) => switch (transaction) {
  Transfer(:final toAmount) => toAmount,
  _ => null,
};

String? _categoryOf(Transaction transaction) => switch (transaction) {
  Income(:final categoryId) || Expense(:final categoryId) => categoryId,
  Transfer() => null,
};

Object _accountOf(Transaction transaction) => switch (transaction) {
  Income(:final account) || Expense(:final account) => account,
  Transfer(:final from) => from,
};

Object? _destinationOf(Transaction transaction) => switch (transaction) {
  Transfer(:final to) => to,
  _ => null,
};

bool _sameTags(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
