// Turns nutrition changes into planned document writes (AD-12, AD-35), shared
// by the Firestore and the memory writer. No SDK import here.

import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_food_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_plan_item_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_profile_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_weight_dto.dart';
import 'package:our_money/data/firestore/nutrition/shopping_tick_dto.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

/// One batch of planned nutrition writes: one `write_id`, one `edited_at`.
@immutable
final class NutritionPlannedBatch {
  /// Creates a batch.
  const new({
    required this.writeId,
    required this.editedAt,
    required this.writes,
    required this.changes,
  });

  /// The UUID v7 of the batch.
  final String writeId;

  /// The device time of the batch.
  final DateTime editedAt;

  /// The document writes, in the order of [changes].
  final List<PlannedWrite> writes;

  /// The changes with the fields the planner stamped.
  final List<NutritionChange> changes;
}

/// Plans the writes of [NutritionChange]s for user [uid] in household
/// [householdId].
final class NutritionWritePlanner {
  /// Creates a planner.
  const new({
    required this.householdId,
    required this.uid,
    required this.clock,
    required this.newWriteId,
    this.docsPerBatch = nutritionDocsPerBatch,
  });

  /// The household the documents belong to.
  final String householdId;

  /// The signed-in user, in `updated_by` and on create `created_by`.
  final String uid;

  /// The device clock.
  final DateTime Function() clock;

  /// Makes the `write_id` of each batch (a UUID v7).
  final String Function() newWriteId;

  /// How many documents one batch holds at most.
  final int docsPerBatch;

  /// Plans [changes], or returns [ConflictFailure] for a restore after
  /// [nutritionRestoreWindow] and [InvalidDataFailure] for anything else
  /// that is not valid. Nothing is planned on a failure.
  Result<List<NutritionPlannedBatch>, Failure> plan(
    List<NutritionChange> changes,
  ) {
    final now = clock().toUtc();
    for (final change in changes) {
      final failure = _check(change, now);
      if (failure != null) return Err(failure);
    }
    final batches = <NutritionPlannedBatch>[];
    for (var start = 0; start < changes.length; start += docsPerBatch) {
      final end = start + docsPerBatch;
      final chunk = changes.sublist(
        start,
        end > changes.length ? changes.length : end,
      );
      final writeId = newWriteId();
      final writes = <PlannedWrite>[];
      final stamped = <NutritionChange>[];
      for (final change in chunk) {
        final (write, stampedChange) = _plan(change, writeId, now);
        writes.add(write);
        stamped.add(stampedChange);
      }
      batches.add(
        NutritionPlannedBatch(
          writeId: writeId,
          editedAt: now,
          writes: writes,
          changes: stamped,
        ),
      );
    }
    return Ok(batches);
  }

  Failure? _check(NutritionChange change, DateTime now) {
    if (change.op == WriteOp.restore) {
      final deletedAt = change.deletedAt;
      if (deletedAt == null) return const InvalidDataFailure();
      if (now.difference(deletedAt.toUtc()) > nutritionRestoreWindow) {
        return const ConflictFailure();
      }
    }
    if (change is PlanItemChange &&
        change.item.unplanned &&
        change.item.status != ItemStatus.eaten) {
      return const InvalidDataFailure();
    }
    return null;
  }

  WriteStamp _stamp(WriteOp op, String writeId, DateTime now) =>
      WriteStamp(writeOp: op, writeId: writeId, editedAt: now, updatedBy: uid);

  PlannedWrite _write(
    String collection,
    String id,
    WriteOp op,
    Map<String, Object?> data,
  ) => PlannedWrite(
    path: nutritionDocPath(householdId, collection, id),
    data: data,
    merge: op != WriteOp.create,
  );

  DateTime? _deletedAt(WriteOp op, DateTime? stored, DateTime now) =>
      switch (op) {
        WriteOp.delete => now,
        WriteOp.restore || WriteOp.create => null,
        _ => stored,
      };

  (PlannedWrite, NutritionChange) _plan(
    NutritionChange change,
    String writeId,
    DateTime now,
  ) {
    final op = change.op;
    final created = op == WriteOp.create;
    final stamp = _stamp(op, writeId, now);
    final createdBy = created ? uid : null;
    final createdAt = created ? now : null;
    switch (change) {
      case FoodChange(:final food):
        final next = food.copyWith(
          editedAt: now,
          deletedAt: _deletedAt(op, food.deletedAt, now),
          createdBy: created ? uid : food.createdBy,
        );
        final dto = NutritionFoodDto.fromFood(
          next,
          stamp: stamp,
          createdBy: createdBy,
          createdAt: createdAt,
        );
        return (
          _write(nutritionFoodsCollection, next.id, op, dto.toMap()),
          FoodChange.stored(op, next),
        );
      case ProfileChange(:final profile):
        final next = profile.copyWith(
          editedAt: now,
          deletedAt: _deletedAt(op, profile.deletedAt, now),
          createdBy: created ? uid : profile.createdBy,
        );
        final dto = NutritionProfileDto.fromProfile(
          next,
          stamp: stamp,
          createdBy: createdBy,
          createdAt: createdAt,
        );
        return (
          _write(nutritionProfilesCollection, next.id, op, dto.toMap()),
          ProfileChange.stored(op, next),
        );
      case PlanItemChange(:final item):
        final next = item.copyWith(
          editedAt: now,
          deletedAt: _deletedAt(op, item.deletedAt, now),
          createdBy: created ? uid : item.createdBy,
        );
        final dto = MealPlanItemDto.fromItem(
          next,
          stamp: stamp,
          createdBy: createdBy,
          createdAt: createdAt,
        );
        return (
          _write(nutritionPlanItemsCollection, next.id, op, dto.toMap()),
          PlanItemChange.stored(op, next),
        );
      case WeightChange(:final entry):
        final next = entry.copyWith(
          editedAt: now,
          deletedAt: _deletedAt(op, entry.deletedAt, now),
          createdBy: created ? uid : entry.createdBy,
        );
        final dto = WeightEntryDto.fromEntry(
          next,
          stamp: stamp,
          createdBy: createdBy,
          createdAt: createdAt,
        );
        return (
          _write(nutritionWeightsCollection, next.id, op, dto.toMap()),
          WeightChange.stored(op, next),
        );
      case TickChange(:final tick):
        final next = tick.copyWith(
          editedAt: now,
          deletedAt: _deletedAt(op, tick.deletedAt, now),
          createdBy: created ? uid : tick.createdBy,
        );
        final dto = ShoppingTickDto.fromTick(
          next,
          stamp: stamp,
          createdBy: createdBy,
          createdAt: createdAt,
        );
        return (
          _write(nutritionShoppingTicksCollection, next.id, op, dto.toMap()),
          TickChange.stored(op, next),
        );
    }
  }
}

/// The new ID of a batch, for adapters that do not inject one.
String newNutritionWriteId() => newId();
