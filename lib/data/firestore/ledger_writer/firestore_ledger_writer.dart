import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// [LedgerWriter] on Firestore (AD-20): each planned batch becomes one
/// `WriteBatch`, committed without waiting, so the write lands in the
/// offline cache at once and the SDK sends it when it can.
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
    DateTime Function()? clock,
    String Function()? newWriteId,
  }) : _planner = LedgerWritePlanner(
         householdId: householdId,
         uid: uid,
         membershipId: membershipId,
         accountLookup: accountLookup,
         clock: clock ?? DateTime.now,
         newWriteId: newWriteId ?? newId,
       );

  final FirebaseFirestore _firestore;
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
        return Ok([for (final batch in batches) _commit(batch)]);
    }
  }

  LedgerBatch _commit(PlannedBatch planned) {
    final batch = _firestore.batch();
    for (final write in planned.writes) {
      final ref = _firestore.doc(write.path);
      final data = firestoreData(write.data);
      if (write.merge) {
        batch.set(ref, data, SetOptions(merge: true));
      } else {
        batch.set(ref, data);
      }
    }
    // Not awaited: the batch is in the cache now; the future completes when
    // the server answers, which may be much later when offline.
    final confirmed = batch.commit().then<Result<void, Failure>>(
      (_) => const Ok(null),
      onError: (Object error) => _afterRefusal(planned, error),
    );
    return LedgerBatch(
      writeId: planned.writeId,
      editedAt: planned.editedAt,
      changes: planned.changes,
      confirmed: confirmed,
    );
  }

  Future<Result<void, Failure>> _afterRefusal(
    PlannedBatch planned,
    Object error,
  ) async {
    const rejected = Err<void, Failure>(SyncRejectedFailure());
    final denied = error is FirebaseException && error.code == _denied;
    if (!denied || !planned.createsOnly) return rejected;
    try {
      for (final write in planned.writes) {
        final snapshot = await _firestore
            .doc(write.path)
            .get(const GetOptions(source: Source.server));
        if (!snapshot.exists) return rejected;
      }
      return const Ok(null);
    } on Object {
      return rejected;
    }
  }

  static const String _denied = 'permission-denied';
}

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
