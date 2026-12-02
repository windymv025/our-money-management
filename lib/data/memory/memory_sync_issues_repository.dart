import 'dart:async';

import 'package:our_money/domain/sync/sync_issues.dart';

/// [SyncIssuesRepository] held in memory, for tests: nothing refused until
/// a test sets [issues]. It records the calls of [markSeen],
/// [markAnnounced] and [drop], and applies them as the outbox does: seen
/// and told flags on the refused batches and receipts of that document,
/// and a dropped batch gone (an older edit whose version is in the history
/// is dropped once seen).
class MemorySyncIssuesRepository implements SyncIssuesRepository {
  /// Creates the repository with [issues].
  new({SyncIssues? issues}) : _issues = issues ?? SyncIssues.none;

  SyncIssues _issues;
  final StreamController<SyncIssues> _changes =
      StreamController<SyncIssues>.broadcast();

  /// Each [markSeen] call: the household and the transaction.
  final List<(String, String)> seen = [];

  /// Each [markAnnounced] call: the household and the keys.
  final List<(String, Set<String>)> announced = [];

  /// Each [drop] call: the household and the `writeId`.
  final List<(String, String)> dropped = [];

  /// The issues now.
  SyncIssues get issues => _issues;

  /// Sets the issues and tells every listener.
  set issues(SyncIssues value) {
    _issues = value;
    _changes.add(value);
  }

  @override
  Stream<SyncIssues> watchIssues() {
    StreamSubscription<SyncIssues>? changes;
    late final StreamController<SyncIssues> controller;
    controller = StreamController<SyncIssues>(
      onListen: () {
        controller.add(_issues);
        changes = _changes.stream.listen(controller.add);
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<void> markSeen(String householdId, String transactionId) async {
    seen.add((householdId, transactionId));
    issues = SyncIssues(
      rejected: [
        for (final change in _issues.rejected)
          if (change.householdId == householdId &&
              change.documentIds.contains(transactionId))
            if (change.reason == RejectReason.olderEdit &&
                change.rejectedVersionWritten)
              ...const <RejectedChange>[]
            else
              _copy(change, seen: true)
          else
            change,
      ],
      receipts: [
        for (final receipt in _issues.receipts)
          if (receipt.householdId == householdId &&
              receipt.documentId == transactionId)
            EditReceipt(
              householdId: receipt.householdId,
              documentId: receipt.documentId,
              editedAt: receipt.editedAt,
              serverUpdatedAt: receipt.serverUpdatedAt,
              seen: true,
              announced: receipt.announced,
            )
          else
            receipt,
      ],
    );
  }

  @override
  Future<void> markAnnounced(String householdId, Set<String> keys) async {
    announced.add((householdId, {...keys}));
    issues = SyncIssues(
      rejected: [
        for (final change in _issues.rejected)
          if (change.householdId == householdId &&
              keys.contains(change.writeId))
            _copy(change, announced: true)
          else
            change,
      ],
      receipts: [
        for (final receipt in _issues.receipts)
          if (receipt.householdId == householdId &&
              keys.contains(receipt.documentId))
            EditReceipt(
              householdId: receipt.householdId,
              documentId: receipt.documentId,
              editedAt: receipt.editedAt,
              serverUpdatedAt: receipt.serverUpdatedAt,
              seen: receipt.seen,
              announced: true,
            )
          else
            receipt,
      ],
    );
  }

  @override
  Future<void> drop(String householdId, String writeId) async {
    dropped.add((householdId, writeId));
    issues = SyncIssues(
      rejected: [
        for (final change in _issues.rejected)
          if (change.householdId != householdId || change.writeId != writeId)
            change,
      ],
      receipts: _issues.receipts,
    );
  }

  static RejectedChange _copy(
    RejectedChange change, {
    bool? seen,
    bool? announced,
  }) => RejectedChange(
    writeId: change.writeId,
    householdId: change.householdId,
    reason: change.reason,
    editedAt: change.editedAt,
    rejectedAt: change.rejectedAt,
    changeCount: change.changeCount,
    documentIds: change.documentIds,
    transactions: change.transactions,
    seen: seen ?? change.seen,
    announced: announced ?? change.announced,
    rejectedVersionWritten: change.rejectedVersionWritten,
  );
}
