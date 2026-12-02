import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// [LedgerWriter] on Firestore (AD-20): each planned batch becomes one
/// `WriteBatch`, committed without waiting, so the write lands in the
/// offline cache at once and the SDK sends it when it can.
///
/// With an `outbox`, each batch is kept there ([LedgerOutbox.record],
/// awaited) before its commit, and the outbox learns how the commit ended
/// ([LedgerOutbox.committed]).
///
/// [LedgerBatch.confirmed] completes with [Ok] when the server takes the
/// batch. A batch the rules refuse is still [Ok] when it only creates
/// documents and the server already has every one of them: the same
/// deterministic ID was created before (AD-7, AD-12). Any other refusal is
/// `Err(SyncRejectedFailure())`.
final class FirestoreLedgerWriter implements LedgerWriter {
  /// Creates the writer of [uid], holding [membershipId], in household
  /// [householdId].
  new({
    required this._firestore,
    required String householdId,
    required String uid,
    required String membershipId,
    required AccountLookup accountLookup,
    this._outbox,
    DateTime Function()? clock,
    String Function()? newWriteId,
  }) : _householdId = householdId,
       _uid = uid,
       _planner = LedgerWritePlanner(
         householdId: householdId,
         uid: uid,
         membershipId: membershipId,
         accountLookup: accountLookup,
         clock: clock ?? DateTime.now,
         newWriteId: newWriteId ?? newId,
       );

  final FirebaseFirestore _firestore;
  final String _householdId;
  final String _uid;
  final LedgerOutbox? _outbox;
  final LedgerWritePlanner _planner;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    final planned = _planner.plan(operations);
    switch (planned) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final batches):
        final written = <LedgerBatch>[];
        final outbox = _outbox;
        for (final batch in batches) {
          if (outbox != null) await outbox.record(_householdId, _uid, batch);
          written.add(_commit(batch));
        }
        return Ok(written);
    }
  }

  LedgerBatch _commit(PlannedBatch planned) {
    // Not awaited: the batch is in the cache now; the future completes when
    // the server answers, which may be much later when offline.
    final outcome = commitPlannedWrites(_firestore, planned.writes);
    final outbox = _outbox;
    if (outbox != null) {
      unawaited(
        outcome.then((result) => outbox.committed(planned.writeId, result)),
      );
    }
    return LedgerBatch(
      writeId: planned.writeId,
      editedAt: planned.editedAt,
      changes: planned.changes,
      confirmed: outcome.then<Result<void, Failure>>(
        (result) => result == CommitOutcome.taken
            ? const Ok(null)
            : const Err(SyncRejectedFailure()),
      ),
    );
  }
}

/// Commits [writes] as one `WriteBatch` (the writer's batches, and the
/// outbox sending one again). The batch is in the cache once this returns;
/// the future completes when the server answers.
///
/// [CommitOutcome.taken] when the server took it, or refused a batch it
/// already has: every created document is there (the same deterministic ID
/// created before, AD-7, AD-12) and every other document carries the
/// batch's `write_id` (the batch was sent again);
/// [CommitOutcome.refused] for any other `permission-denied`;
/// [CommitOutcome.failed] for any other error. Never completes with an
/// error.
Future<CommitOutcome> commitPlannedWrites(
  FirebaseFirestore firestore,
  List<PlannedWrite> writes,
) {
  final Future<void> committed;
  try {
    final batch = firestore.batch();
    for (final write in writes) {
      final ref = firestore.doc(write.path);
      final data = firestoreData(write.data);
      if (write.merge) {
        batch.set(ref, data, SetOptions(merge: true));
      } else {
        batch.set(ref, data);
      }
    }
    committed = batch.commit();
  } on Object {
    return Future.value(CommitOutcome.failed);
  }
  return committed.then<CommitOutcome>(
    (_) => CommitOutcome.taken,
    onError: (Object error) => _afterRefusal(firestore, writes, error),
  );
}

Future<CommitOutcome> _afterRefusal(
  FirebaseFirestore firestore,
  List<PlannedWrite> writes,
  Object error,
) async {
  final code = error is FirebaseException ? error.code : null;
  if (code != _denied) return CommitOutcome.failed;
  try {
    for (final write in writes) {
      final snapshot = await firestore
          .doc(write.path)
          .get(const GetOptions(source: Source.server));
      if (!write.isTakenIn(snapshot.data())) return CommitOutcome.refused;
    }
    return CommitOutcome.taken;
  } on Object {
    return CommitOutcome.refused;
  }
}

const String _denied = 'permission-denied';

/// [data] as Firestore takes it: [serverTime] becomes
/// `FieldValue.serverTimestamp()` and every `DateTime` a `Timestamp`, in
/// nested maps and lists too.
Map<String, Object?> firestoreData(Map<String, Object?> data) => {
  for (final entry in data.entries) entry.key: _firestoreValue(entry.value),
};

Object? _firestoreValue(Object? value) => switch (value) {
  ServerTime() => FieldValue.serverTimestamp(),
  final DateTime moment => Timestamp.fromDate(moment),
  final Map<String, Object?> map => firestoreData(map),
  final List<Object?> list => [for (final item in list) _firestoreValue(item)],
  _ => value,
};
