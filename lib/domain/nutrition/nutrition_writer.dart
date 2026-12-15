import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';

/// How long a soft-deleted nutrition document can be restored (AD-12).
const Duration nutritionRestoreWindow = Duration(days: 30);

/// One change to one nutrition document, as a use case asks for it.
///
/// The writer stamps the fields it owns (`editedAt`, `deletedAt`, and on a
/// create `createdBy`); the values a use case passes for them are ignored,
/// except that the entity of a `restore` is the deleted one as stored, so the
/// writer can check the restore window. Only `create`, `update`, `delete` and
/// `restore` exist (AD-35).
@immutable
sealed class NutritionChange {
  const new();

  /// What the change does.
  WriteOp get op;

  /// The ID of the document the change writes.
  String get id;

  /// When the entity was deleted, as the use case read it.
  DateTime? get deletedAt;
}

/// A change to a food (Thực phẩm).
final class FoodChange extends NutritionChange {
  /// Creates [food].
  const new create(this.food) : op = WriteOp.create;

  /// Saves [food] over the stored one.
  const new update(this.food) : op = WriteOp.update;

  /// Soft-deletes [food].
  const new delete(this.food) : op = WriteOp.delete;

  /// Restores the deleted [food], as stored.
  const new restore(this.food) : op = WriteOp.restore;

  /// The change [op] of [food] as the writer stamped it.
  const new stored(this.op, this.food);

  @override
  final WriteOp op;

  /// The food.
  final NutritionFood food;

  @override
  String get id => food.id;

  @override
  DateTime? get deletedAt => food.deletedAt;
}

/// A change to a profile (Hồ sơ ăn uống).
final class ProfileChange extends NutritionChange {
  /// Creates [profile].
  const new create(this.profile) : op = WriteOp.create;

  /// Saves [profile] over the stored one.
  const new update(this.profile) : op = WriteOp.update;

  /// Soft-deletes [profile].
  const new delete(this.profile) : op = WriteOp.delete;

  /// Restores the deleted [profile], as stored.
  const new restore(this.profile) : op = WriteOp.restore;

  /// The change [op] of [profile] as the writer stamped it.
  const new stored(this.op, this.profile);

  @override
  final WriteOp op;

  /// The profile.
  final NutritionProfile profile;

  @override
  String get id => profile.id;

  @override
  DateTime? get deletedAt => profile.deletedAt;
}

/// A change to a meal plan item.
final class PlanItemChange extends NutritionChange {
  /// Creates [item].
  const new create(this.item) : op = WriteOp.create;

  /// Saves [item] over the stored one.
  const new update(this.item) : op = WriteOp.update;

  /// Soft-deletes [item].
  const new delete(this.item) : op = WriteOp.delete;

  /// Restores the deleted [item], as stored.
  const new restore(this.item) : op = WriteOp.restore;

  /// The change [op] of [item] as the writer stamped it.
  const new stored(this.op, this.item);

  @override
  final WriteOp op;

  /// The item.
  final MealPlanItem item;

  @override
  String get id => item.id;

  @override
  DateTime? get deletedAt => item.deletedAt;
}

/// A change to a weight entry.
final class WeightChange extends NutritionChange {
  /// Creates [entry].
  const new create(this.entry) : op = WriteOp.create;

  /// Saves [entry] over the stored one.
  const new update(this.entry) : op = WriteOp.update;

  /// Soft-deletes [entry].
  const new delete(this.entry) : op = WriteOp.delete;

  /// Restores the deleted [entry], as stored.
  const new restore(this.entry) : op = WriteOp.restore;

  /// The change [op] of [entry] as the writer stamped it.
  const new stored(this.op, this.entry);

  @override
  final WriteOp op;

  /// The entry.
  final WeightEntry entry;

  @override
  String get id => entry.id;

  @override
  DateTime? get deletedAt => entry.deletedAt;
}

/// A change to a shopping tick. The ID is a UUID v5, so two devices that tick
/// the same row write the same document: the first creates it, the next ones
/// update it (`write_op` update).
final class TickChange extends NutritionChange {
  /// Creates [tick], the first time anyone ticks that row.
  const new create(this.tick) : op = WriteOp.create;

  /// Changes the stored [tick] (bought or not).
  const new update(this.tick) : op = WriteOp.update;

  /// The change [op] of [tick] as the writer stamped it.
  const new stored(this.op, this.tick);

  @override
  final WriteOp op;

  /// The tick.
  final ShoppingTick tick;

  @override
  String get id => tick.id;

  @override
  DateTime? get deletedAt => tick.deletedAt;
}

/// The changes of one batch with the fields the writer stamped, and how the
/// server took it.
@immutable
final class NutritionBatch {
  /// Creates a batch.
  const new({
    required this.writeId,
    required this.editedAt,
    required this.changes,
    required this.confirmed,
  });

  /// The UUID v7 of the batch, in `write_id` of each of its documents.
  final String writeId;

  /// The device time of the batch, in `edited_at` of each of its documents.
  final DateTime editedAt;

  /// The changes as stored: `editedAt`, `deletedAt` and `createdBy` stamped.
  final List<NutritionChange> changes;

  /// Completes once the server took the batch ([Ok]) or refused it
  /// (`Err(SyncRejectedFailure())`). It never completes with an error.
  final Future<Result<void, Failure>> confirmed;
}

/// The single gate for every nutrition write (AD-35).
///
/// It stamps the fields of the write protocol (AD-12) and splits the changes
/// into batches that fit the lookup limit of the Rules. There is no outbox,
/// edit history or companion record.
abstract interface class NutritionWriter {
  /// Writes [changes] in order.
  ///
  /// Completes once every batch is applied on the device, without waiting
  /// for the server; each [NutritionBatch.confirmed] tells what the server
  /// did. On a failure nothing is written: [ConflictFailure] for a restore
  /// after [nutritionRestoreWindow], [InvalidDataFailure] for anything else
  /// that is not valid.
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  );
}
