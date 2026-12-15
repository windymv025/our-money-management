import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/ledger_writer/firestore_ledger_writer.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_write_plan.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

/// [NutritionWriter] on Firestore (AD-35): each planned batch becomes one
/// `WriteBatch`, committed without waiting, so the write lands in the offline
/// cache at once and the SDK sends it when it can. There is no outbox: a
/// batch the app loses before it is sent is lost (AD-35).
///
/// [NutritionBatch.confirmed] completes with [Ok] when the server takes the
/// batch. A batch the Rules refuse is still [Ok] when it only creates
/// documents and the server has every one already (the same deterministic ID
/// created before, AD-7, AD-12). Any other refusal is
/// `Err(SyncRejectedFailure())`.
final class FirestoreNutritionWriter implements NutritionWriter {
  /// Creates the writer of [uid] in household [householdId].
  new({
    required this._firestore,
    required String householdId,
    required String uid,
    DateTime Function()? clock,
    String Function()? newWriteId,
  }) : _planner = NutritionWritePlanner(
         householdId: householdId,
         uid: uid,
         clock: clock ?? DateTime.now,
         newWriteId: newWriteId ?? newId,
       );

  final FirebaseFirestore _firestore;
  final NutritionWritePlanner _planner;

  @override
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  ) async {
    switch (_planner.plan(changes)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final batches):
        return Ok([for (final batch in batches) _commit(batch)]);
    }
  }

  NutritionBatch _commit(NutritionPlannedBatch planned) {
    // Not awaited: the batch is in the cache now; the future completes when
    // the server answers, which may be much later when offline.
    final outcome = commitPlannedWrites(_firestore, planned.writes);
    return NutritionBatch(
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
