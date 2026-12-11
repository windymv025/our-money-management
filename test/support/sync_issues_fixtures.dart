import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import 'fake_household_repository.dart';

/// A change of household [householdId] (the test household by default)
/// the server refused for [reason], with [transactions] (their IDs, and
/// [documentIds] when given, as its documents).
RejectedChange refusedChange(
  String writeId, {
  RejectReason? reason,
  List<Transaction> transactions = const [],
  List<String>? documentIds,
  int? changeCount,
  DateTime? editedAt,
  bool seen = false,
  bool announced = false,
  bool rejectedVersionWritten = false,
  String householdId = testHouseholdId,
}) {
  final ids = documentIds ?? [for (final t in transactions) t.id];
  return RejectedChange(
    writeId: writeId,
    householdId: householdId,
    reason: reason,
    editedAt: editedAt ?? DateTime.utc(2026, 11, 24, 13, 10),
    rejectedAt: DateTime.utc(2026, 11, 24, 13, 11),
    changeCount: changeCount ?? ids.length,
    documentIds: ids,
    transactions: transactions,
    seen: seen,
    announced: announced,
    rejectedVersionWritten: rejectedVersionWritten,
  );
}

/// The receipt of the user's edit of [documentId] at [editedAt], stored by
/// the server at [serverUpdatedAt].
EditReceipt editReceipt(
  String documentId, {
  required DateTime editedAt,
  required DateTime serverUpdatedAt,
  bool seen = false,
  bool announced = false,
}) => EditReceipt(
  householdId: testHouseholdId,
  documentId: documentId,
  editedAt: editedAt,
  serverUpdatedAt: serverUpdatedAt,
  seen: seen,
  announced: announced,
);

/// An edit history entry of [after] by [by] at [at].
HistoryEntry historyEntry(
  String id, {
  required Transaction after,
  required String by,
  required DateTime at,
  Transaction? before,
  WriteOp op = WriteOp.update,
  bool rejectedVersion = false,
  String? via,
}) => HistoryEntry(
  id: id,
  transactionId: after.id,
  op: op,
  before: before,
  after: after,
  editedBy: by,
  editedAt: at,
  via: via,
  rejectedVersion: rejectedVersion,
);

/// The override of [syncIssuesRepositoryProvider] with [repository].
Override syncIssuesOverride(MemorySyncIssuesRepository repository) =>
    syncIssuesRepositoryProvider.overrideWithValue(repository);
