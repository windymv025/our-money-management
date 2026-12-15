import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

/// The use cases of the food catalog (Thực phẩm, FR-74, AD-35). Every write
/// goes through [NutritionWriter]; nothing needs the network.
final class NutritionFoodUseCases {
  /// Creates the use cases over [writer].
  const new({required this.writer, this.newFoodId = newId});

  /// The gate every write goes through.
  final NutritionWriter writer;

  /// Makes the ID of a new food (a UUID v7).
  final String Function() newFoodId;

  /// [food] with the text trimmed, the empty optional texts removed and, for
  /// the unit `g`, one gram per unit.
  NutritionFood tidy(NutritionFood food) {
    final shortName = food.shortName?.trim();
    final note = food.note?.trim();
    return food.copyWith(
      name: food.name.trim(),
      shortName: shortName == null || shortName.isEmpty ? null : shortName,
      unit: food.unit.trim(),
      group: food.group.trim(),
      note: note == null || note.isEmpty ? null : note,
      gramsPerUnit: isGramUnit(food.unit) ? 1 : food.gramsPerUnit,
    );
  }

  /// Creates [draft] as a new food among [existing].
  ///
  /// [InvalidDataFailure] when a field is out of range or the name is empty;
  /// [ConflictFailure] when a live food already has the name.
  Future<Result<NutritionFood, Failure>> create(
    NutritionFood draft, {
    required Iterable<NutritionFood> existing,
  }) async {
    final food = tidy(draft).copyWith(
      id: newFoodId(),
      deletedAt: null,
      importBatchId: null,
      sortOrder: null,
    );
    if (foodIssues(food).isNotEmpty) return const Err(InvalidDataFailure());
    if (foodNameTaken(existing, food.name)) return const Err(ConflictFailure());
    return await _write(FoodChange.create(food), food);
  }

  /// Saves [edited] over the stored food. The ID, the import batch, the sort
  /// order and the deletion stay those of [stored].
  Future<Result<NutritionFood, Failure>> update(
    NutritionFood stored,
    NutritionFood edited, {
    required Iterable<NutritionFood> existing,
  }) async {
    if (stored.deletedAt != null) return const Err(NotFoundFailure());
    final food = tidy(edited).copyWith(
      id: stored.id,
      importBatchId: stored.importBatchId,
      sortOrder: stored.sortOrder,
      deletedAt: null,
    );
    if (foodIssues(food).isNotEmpty) return const Err(InvalidDataFailure());
    if (foodNameTaken(existing, food.name, exceptId: stored.id)) {
      return const Err(ConflictFailure());
    }
    return await _write(FoodChange.update(food), food);
  }

  /// Soft-deletes [stored]; it can be restored for 30 days. Meal plan items
  /// that use it keep counting it.
  Future<Result<NutritionFood, Failure>> delete(NutritionFood stored) =>
      _write(FoodChange.delete(stored), stored);

  /// Restores the deleted [stored]. [ConflictFailure] after
  /// [nutritionRestoreWindow], or when a live food of [existing] has its name.
  Future<Result<NutritionFood, Failure>> restore(
    NutritionFood stored, {
    Iterable<NutritionFood> existing = const [],
  }) {
    if (stored.deletedAt == null) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    if (foodNameTaken(existing, stored.name, exceptId: stored.id)) {
      return Future.value(const Err(ConflictFailure()));
    }
    return _write(FoodChange.restore(stored), stored);
  }

  Future<Result<NutritionFood, Failure>> _write(
    NutritionChange change,
    NutritionFood food,
  ) async {
    final written = await writer.write([change]);
    return switch (written) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_stamped(value) ?? food),
    };
  }

  /// The food as the writer stamped it, or `null` when the batches do not
  /// hold it.
  NutritionFood? _stamped(List<NutritionBatch> batches) {
    for (final batch in batches) {
      for (final change in batch.changes) {
        if (change is FoodChange) return change.food;
      }
    }
    return null;
  }
}
