// Changes the server refused or did not keep (AD-20, Story 3.12): why a
// batch was refused, the batches kept on the device for the user to look
// at, and the edits the server took but another edit overwrote.

import 'package:meta/meta.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// How far ahead of the server the device clock may be: the rules take an
/// `edited_at` at most this much after `request.time` (AD-12).
const Duration clockSkewLimit = Duration(minutes: 5);

/// How far ahead of the server the device clock may be for a batch refused
/// for [RejectReason.clockSkew] to be sent again: a minute under
/// [clockSkewLimit], for the delay of measuring it.
const Duration clockSettledLimit = Duration(minutes: 4);

/// Why the server refused a batch (AD-20), in the order they are checked.
enum RejectReason {
  /// The membership is no longer active, or may no longer write.
  lostPermission,

  /// `config/app.min_write_schema` is above the batch's `schema_version`.
  oldSchema,

  /// A document the batch changes was deleted on another device (delete
  /// wins over edit).
  deleted,

  /// The batch's `edited_at` is more than [clockSkewLimit] ahead of the
  /// server: the device clock is fast.
  clockSkew,

  /// The server has a later edit of a document the batch updates.
  olderEdit,

  /// None of the above.
  unknown;

  /// The reason stored as [value], or `null` when [value] is not one.
  static RejectReason? fromName(Object? value) {
    for (final reason in values) {
      if (reason.name == value) return reason;
    }
    return null;
  }
}

/// What the device read from the server about a refused batch, to tell
/// why ([classifyRejection]).
@immutable
final class RejectionFacts {
  /// Creates the facts.
  const new({
    required this.canWrite,
    required this.minWriteSchema,
    required this.batchSchema,
    required this.targetDeleted,
    required this.batchEditedAt,
    required this.serverNow,
    required this.isUpdate,
    this.serverEditedAt,
  });

  /// Whether the writer's membership is active with a role that writes
  /// (owner or editor) and its writes are not locked.
  final bool canWrite;

  /// `config/app.min_write_schema` (1 when not set).
  final int minWriteSchema;

  /// The `schema_version` of the batch.
  final int batchSchema;

  /// Whether a document the batch updates or deletes is deleted on the
  /// server.
  final bool targetDeleted;

  /// The `edited_at` of the batch, UTC.
  final DateTime batchEditedAt;

  /// The server time, measured now.
  final DateTime serverNow;

  /// The latest `edited_at` on the server of the documents the batch
  /// updates, or `null` when not known.
  final DateTime? serverEditedAt;

  /// Whether the batch updates a document.
  final bool isUpdate;
}

/// Why the server refused a batch with [f] (AD-20): the first of these that
/// holds, in order — lost permission, old schema, deleted, clock skew,
/// older edit — otherwise [RejectReason.unknown].
RejectReason classifyRejection(RejectionFacts f) {
  if (!f.canWrite) return RejectReason.lostPermission;
  if (f.minWriteSchema > f.batchSchema) return RejectReason.oldSchema;
  if (f.targetDeleted) return RejectReason.deleted;
  if (f.batchEditedAt.isAfter(f.serverNow.add(clockSkewLimit))) {
    return RejectReason.clockSkew;
  }
  final server = f.serverEditedAt;
  if (f.isUpdate && server != null && !server.isBefore(f.batchEditedAt)) {
    return RejectReason.olderEdit;
  }
  return RejectReason.unknown;
}

/// A batch the server refused, kept on this device until the user drops it
/// (or, for [RejectReason.olderEdit], until its version is in the edit
/// history and the user looked at it).
@immutable
final class RejectedChange {
  /// Creates the change.
  new({
    required this.writeId,
    required this.householdId,
    required this.editedAt,
    required this.rejectedAt,
    required this.changeCount,
    required List<String> documentIds,
    required List<Transaction> transactions,
    this.reason,
    this.seen = false,
    this.announced = false,
    this.rejectedVersionWritten = false,
  }) : documentIds = List.unmodifiable(documentIds),
       transactions = List.unmodifiable(transactions);

  /// The batch's `write_id`.
  final String writeId;

  /// The household it was written to.
  final String householdId;

  /// Why the server refused it, or `null` until the device could tell.
  final RejectReason? reason;

  /// The batch's `edited_at` (device time), UTC.
  final DateTime editedAt;

  /// When the server refused it (device time), UTC.
  final DateTime rejectedAt;

  /// How many changes the batch holds.
  final int changeCount;

  /// The IDs of the documents the batch writes.
  final List<String> documentIds;

  /// The transactions as this device wrote them, in the batch's order.
  final List<Transaction> transactions;

  /// Whether the user opened the details of one of its transactions.
  final bool seen;

  /// Whether the user was told about it once.
  final bool announced;

  /// Whether its version is in the edit history on the server
  /// (`rejected_version`, [RejectReason.olderEdit] only).
  final bool rejectedVersionWritten;

  /// Whether its version is safe in the edit history on the server (an
  /// older edit whose `rejected_version` was written): dropping it loses
  /// nothing.
  bool get keptInHistory =>
      reason == RejectReason.olderEdit && rejectedVersionWritten;

  /// How many changes of the batch are not transactions (accounts,
  /// categories, account groups).
  int get otherCount {
    final others = changeCount - transactions.length;
    return others > 0 ? others : 0;
  }

  @override
  bool operator ==(Object other) =>
      other is RejectedChange &&
      other.writeId == writeId &&
      other.householdId == householdId &&
      other.reason == reason &&
      other.editedAt == editedAt &&
      other.rejectedAt == rejectedAt &&
      other.changeCount == changeCount &&
      _sameList(other.documentIds, documentIds) &&
      _sameList(other.transactions, transactions) &&
      other.seen == seen &&
      other.announced == announced &&
      other.rejectedVersionWritten == rejectedVersionWritten;

  @override
  int get hashCode => Object.hash(
    writeId,
    householdId,
    reason,
    editedAt,
    rejectedAt,
    changeCount,
    Object.hashAll(documentIds),
    Object.hashAll(transactions),
    seen,
    announced,
    rejectedVersionWritten,
  );

  @override
  String toString() => 'RejectedChange(${reason?.name}, $changeCount)';
}

/// What this device knows of one document of a batch the server took
/// (AD-20), kept 30 days to tell when another edit overwrote it.
@immutable
final class EditReceipt {
  /// Creates the receipt.
  const new({
    required this.householdId,
    required this.documentId,
    required this.editedAt,
    this.serverUpdatedAt,
    this.seen = false,
    this.announced = false,
  });

  /// The household of the document.
  final String householdId;

  /// The ID of the document.
  final String documentId;

  /// The batch's `edited_at`, UTC.
  final DateTime editedAt;

  /// When the server stored the batch's write, or `null` when not known.
  final DateTime? serverUpdatedAt;

  /// Whether the user opened the details of the document since.
  final bool seen;

  /// Whether the user was told it was overwritten.
  final bool announced;

  @override
  bool operator ==(Object other) =>
      other is EditReceipt &&
      other.householdId == householdId &&
      other.documentId == documentId &&
      other.editedAt == editedAt &&
      other.serverUpdatedAt == serverUpdatedAt &&
      other.seen == seen &&
      other.announced == announced;

  @override
  int get hashCode => Object.hash(
    householdId,
    documentId,
    editedAt,
    serverUpdatedAt,
    seen,
    announced,
  );
}

/// The refused batches and the receipts this device keeps, every household
/// together; [of] keeps one household.
@immutable
final class SyncIssues {
  /// Creates the issues.
  new({
    List<RejectedChange> rejected = const [],
    List<EditReceipt> receipts = const [],
  }) : rejected = List.unmodifiable(rejected),
       receipts = List.unmodifiable(receipts);

  /// Nothing refused, no receipt.
  static final SyncIssues none = SyncIssues();

  /// The refused batches.
  final List<RejectedChange> rejected;

  /// The receipts of the batches the server took.
  final List<EditReceipt> receipts;

  /// The issues of household [householdId] only.
  SyncIssues of(String householdId) => SyncIssues(
    rejected: [
      for (final change in rejected)
        if (change.householdId == householdId) change,
    ],
    receipts: [
      for (final receipt in receipts)
        if (receipt.householdId == householdId) receipt,
    ],
  );

  /// How many refused batches household [householdId] has.
  int rejectedCountOf(String householdId) =>
      rejected.where((change) => change.householdId == householdId).length;

  /// How many refused batches dropping would lose, in household
  /// [householdId] or, without it, every household: all but older edits
  /// whose version is in the edit history already
  /// ([RejectedChange.keptInHistory]).
  int lostIfDropped([String? householdId]) => rejected
      .where(
        (change) =>
            !change.keptInHistory &&
            (householdId == null || change.householdId == householdId),
      )
      .length;

  @override
  bool operator ==(Object other) =>
      other is SyncIssues &&
      _sameList(other.rejected, rejected) &&
      _sameList(other.receipts, receipts);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(rejected), Object.hashAll(receipts));

  @override
  String toString() =>
      'SyncIssues(${rejected.length} rejected, ${receipts.length} receipts)';
}

/// Where the refused batches and the receipts of this device are kept: the
/// outbox (AD-20). No method throws.
abstract interface class SyncIssuesRepository {
  /// The current issues first, then every change. Never errors.
  Stream<SyncIssues> watchIssues();

  /// The user opened the details of transaction [transactionId] of
  /// household [householdId]: every refused batch and receipt of it is
  /// seen.
  Future<void> markSeen(String householdId, String transactionId);

  /// The user was told about [keys] of household [householdId]: the
  /// `writeId`s of refused batches and the IDs of overwritten documents.
  Future<void> markAnnounced(String householdId, Set<String> keys);

  /// Drops the refused batch [writeId] of household [householdId]: the
  /// user chose to.
  Future<void> drop(String householdId, String writeId);
}

/// One new issue to tell the user about once ([SyncReview.toAnnounce]).
@immutable
final class SyncAnnouncement {
  /// Creates the announcement.
  const new({required this.key, this.reason, this.overwritten = false});

  /// The key [SyncIssuesRepository.markAnnounced] takes: a batch's
  /// `writeId`, or the ID of an overwritten transaction.
  final String key;

  /// Why the batch was refused; `null` for an overwritten transaction.
  final RejectReason? reason;

  /// Whether another edit overwrote a version the server took.
  final bool overwritten;

  /// Whether the user's version is not kept: an overwritten transaction or
  /// an older edit.
  bool get lost => overwritten || reason == RejectReason.olderEdit;

  @override
  bool operator ==(Object other) =>
      other is SyncAnnouncement &&
      other.key == key &&
      other.reason == reason &&
      other.overwritten == overwritten;

  @override
  int get hashCode => Object.hash(key, reason, overwritten);
}

/// What the open household shows of its sync issues ([syncReview]).
@immutable
final class SyncReview {
  /// Creates the review.
  new({
    Set<String> lostIds = const {},
    Map<String, RejectReason?> rejectedIds = const {},
    List<RejectedChange> rejected = const [],
    List<String> overwrittenIds = const [],
    Map<String, DateTime> overwrittenEdits = const {},
    List<SyncAnnouncement> toAnnounce = const [],
  }) : lostIds = Set.unmodifiable(lostIds),
       rejectedIds = Map.unmodifiable(rejectedIds),
       rejected = List.unmodifiable(rejected),
       overwrittenIds = List.unmodifiable(overwrittenIds),
       overwrittenEdits = Map.unmodifiable(overwrittenEdits),
       toAnnounce = List.unmodifiable(toAnnounce);

  /// Nothing to review.
  static final SyncReview none = SyncReview();

  /// The transactions whose row says "Bản sửa của bạn không được giữ":
  /// overwritten ones not seen yet, and those of an older edit's batch not
  /// seen yet.
  final Set<String> lostIds;

  /// The documents of every refused batch whose reason is not an older
  /// edit, with that reason (`null` while not known).
  final Map<String, RejectReason?> rejectedIds;

  /// Every refused batch kept, latest edit first.
  final List<RejectedChange> rejected;

  /// The transactions another edit overwrote that the user has not seen
  /// yet, latest first.
  final List<String> overwrittenIds;

  /// Every overwritten transaction, seen or not, with the `edited_at` of
  /// the user's version the server did not keep.
  final Map<String, DateTime> overwrittenEdits;

  /// The new issues not told yet: refused batches with a known reason and
  /// overwritten transactions not seen yet.
  final List<SyncAnnouncement> toAnnounce;

  /// "N thay đổi cần xem lại": every refused batch kept plus every
  /// overwritten transaction not seen yet.
  int get count => rejected.length + overwrittenIds.length;

  @override
  bool operator ==(Object other) =>
      other is SyncReview &&
      _sameSet(other.lostIds, lostIds) &&
      _sameMap(other.rejectedIds, rejectedIds) &&
      _sameList(other.rejected, rejected) &&
      _sameList(other.overwrittenIds, overwrittenIds) &&
      _sameMap(other.overwrittenEdits, overwrittenEdits) &&
      _sameList(other.toAnnounce, toAnnounce);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(lostIds),
    Object.hashAll(rejected),
    Object.hashAll(overwrittenIds),
    Object.hashAll(toAnnounce),
  );
}

/// The review of the open household (AD-20, UX-DR255): [issues] of that
/// household only ([SyncIssues.of]), its ledger [snapshot] and the
/// signed-in [uid].
///
/// A receipt was overwritten when the transaction now in [snapshot] was
/// last edited by someone else at a time between the receipt's `edited_at`
/// and its `server_updated_at` (both edits were made at the same time; the
/// later `edited_at` won although it reached the server after this one).
/// Only the latest receipt of a document counts; one without
/// `server_updated_at` never does, nor one of a transaction that does not
/// show ([ledgerVisibility]) or of the fee of a transfer [snapshot] has
/// (the fee folds into its transfer's row).
SyncReview syncReview(SyncIssues issues, LedgerSnapshot snapshot, String uid) {
  final latest = <String, EditReceipt>{};
  for (final receipt in issues.receipts) {
    final known = latest[receipt.documentId];
    if (known == null || receipt.editedAt.isAfter(known.editedAt)) {
      latest[receipt.documentId] = receipt;
    }
  }
  final overwritten = <(EditReceipt, Transaction)>[];
  for (final receipt in latest.values) {
    final serverAt = receipt.serverUpdatedAt;
    if (serverAt == null) continue;
    final transaction = snapshot.transaction(receipt.documentId);
    if (transaction == null || transaction.updatedBy == uid) continue;
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    if (transaction case Expense(:final feeOf?)
        when snapshot.transaction(feeOf) != null) {
      continue;
    }
    final editedAt = transaction.editedAt;
    if (editedAt.isAfter(receipt.editedAt) && editedAt.isBefore(serverAt)) {
      overwritten.add((receipt, transaction));
    }
  }
  overwritten.sort((a, b) => b.$2.editedAt.compareTo(a.$2.editedAt));
  final unseen = [
    for (final (receipt, transaction) in overwritten)
      if (!receipt.seen) transaction.id,
  ];
  final rejected = [...issues.rejected]
    ..sort((a, b) {
      final byTime = b.editedAt.compareTo(a.editedAt);
      return byTime != 0 ? byTime : b.writeId.compareTo(a.writeId);
    });
  final lostIds = <String>{...unseen};
  final rejectedIds = <String, RejectReason?>{};
  for (final change in rejected) {
    if (change.reason == RejectReason.olderEdit) {
      if (!change.seen) lostIds.addAll(change.documentIds);
    } else {
      // Newest first: a document keeps the reason of its latest refusal.
      for (final id in change.documentIds) {
        rejectedIds.putIfAbsent(id, () => change.reason);
      }
    }
  }
  return SyncReview(
    lostIds: lostIds,
    rejectedIds: rejectedIds,
    rejected: rejected,
    overwrittenIds: unseen,
    overwrittenEdits: {
      for (final (receipt, transaction) in overwritten)
        transaction.id: receipt.editedAt,
    },
    toAnnounce: [
      for (final change in rejected.reversed)
        if (change.reason != null && !change.announced)
          SyncAnnouncement(key: change.writeId, reason: change.reason),
      for (final (receipt, transaction) in overwritten.reversed)
        if (!receipt.seen && !receipt.announced)
          SyncAnnouncement(key: transaction.id, overwritten: true),
    ],
  );
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _sameSet<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);

bool _sameMap<K, V>(Map<K, V> a, Map<K, V> b) =>
    a.length == b.length &&
    a.entries.every(
      (entry) => b.containsKey(entry.key) && b[entry.key] == entry.value,
    );
