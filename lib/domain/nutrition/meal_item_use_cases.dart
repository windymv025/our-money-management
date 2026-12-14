import 'dart:math' as math;

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The most a meal item can hold, in the unit of its food (AD-35).
const double mealQuantityMax = 10000;

/// The step of the quantity buttons.
const double mealQuantityStepDefault = 0.5;

/// The step of the quantity buttons for the unit `g`.
const double mealQuantityStepGrams = 10;

/// The longest "cách nấu" text of an item.
const int mealCookingMaxLength = 80;

/// The longest note of an item.
const int mealNoteMaxLength = 500;

/// The status a tap on the status icon moves [status] to (FR-75): open, then
/// eaten, then skipped, then open again.
ItemStatus nextItemStatus(ItemStatus status) => switch (status) {
  ItemStatus.open => ItemStatus.eaten,
  ItemStatus.eaten => ItemStatus.skipped,
  ItemStatus.skipped => ItemStatus.open,
};

/// The step of the quantity buttons for a food of [unit].
double mealQuantityStep(String unit) =>
    isGramUnit(unit) ? mealQuantityStepGrams : mealQuantityStepDefault;

/// Whether [quantity] is one an item accepts: above 0 and at most
/// [mealQuantityMax].
bool mealQuantityValid(double quantity) =>
    quantity.isFinite && quantity > 0 && quantity <= mealQuantityMax;

/// [quantity] one step up or down for [unit]. It stays inside the valid range:
/// at the top it stays at [mealQuantityMax], and a step down that would reach
/// 0 or below leaves it as it is.
double steppedQuantity(double quantity, String unit, {required bool up}) {
  final step = mealQuantityStep(unit);
  if (up) return math.min(quantity + step, mealQuantityMax);
  final next = quantity - step;
  return next > 0 ? next : quantity;
}

/// The quantity a new item of [food] starts with: its suggested portion
/// turned into the unit of the food, to two decimals; 1 when that is not a
/// valid quantity.
double defaultMealQuantity(NutritionFood food) {
  final perUnit = isGramUnit(food.unit) ? 1.0 : food.gramsPerUnit;
  if (perUnit <= 0) return 1;
  final quantity = (foodPortionGrams(food) / perUnit * 100).round() / 100;
  return mealQuantityValid(quantity) ? quantity : 1;
}

/// How much of an item the member may change (FR-75).
enum ItemEditRight {
  /// The owner and an unlocked recorder: everything.
  full,

  /// The member linked to the profile of the item: the status, the quantity,
  /// and an unplanned item's delete.
  own,

  /// Read only.
  none,
}

/// What the signed-in member may do with an item of [profileId]: everything
/// when [canEditAll] (owner, unlocked recorder), the status and the quantity
/// when it is on the profile linked to them ([ownProfileId]), else nothing.
ItemEditRight itemEditRight({
  required bool canEditAll,
  required String? ownProfileId,
  required String profileId,
}) {
  if (canEditAll) return ItemEditRight.full;
  if (ownProfileId != null && ownProfileId == profileId) {
    return ItemEditRight.own;
  }
  return ItemEditRight.none;
}

/// Whether the member may change the status or quantity of an item of
/// [profileId].
bool canEditItem({
  required bool canEditAll,
  required String? ownProfileId,
  required String profileId,
}) =>
    itemEditRight(
      canEditAll: canEditAll,
      ownProfileId: ownProfileId,
      profileId: profileId,
    ) !=
    ItemEditRight.none;

/// One food and how much of it, a line of "Lên thực đơn".
typedef MealLine = ({NutritionFood food, double quantity});

/// The use cases of the meal plan items (FR-75, AD-35). Every write goes
/// through [NutritionWriter]; nothing needs the network.
final class NutritionMealUseCases {
  /// Creates the use cases over [writer].
  const new({required this.writer, this.newItemId = newId});

  /// The gate every write goes through.
  final NutritionWriter writer;

  /// Makes the ID of a new item (a UUID v7).
  final String Function() newItemId;

  /// Moves the status of [stored] to [status]. An unplanned item is always
  /// eaten, so it has no status to change ([InvalidDataFailure]).
  Future<Result<MealPlanItem, Failure>> setStatus(
    MealPlanItem stored,
    ItemStatus status,
  ) {
    if (stored.unplanned) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return edit(stored, stored.copyWith(status: status));
  }

  /// Moves [stored] to the next status of the cycle ([nextItemStatus]).
  Future<Result<MealPlanItem, Failure>> cycleStatus(MealPlanItem stored) =>
      setStatus(stored, nextItemStatus(stored.status));

  /// Gives [stored] the [quantity]; [InvalidDataFailure] when it is not above
  /// 0 or is over [mealQuantityMax].
  Future<Result<MealPlanItem, Failure>> setQuantity(
    MealPlanItem stored,
    double quantity,
  ) => edit(stored, stored.copyWith(quantity: quantity));

  /// Saves [edited] over [stored]: the status, quantity, food, cooking and
  /// note of [edited] are taken, everything else stays that of [stored]. The
  /// text is trimmed and an empty one is removed; an unplanned item stays
  /// eaten.
  Future<Result<MealPlanItem, Failure>> edit(
    MealPlanItem stored,
    MealPlanItem edited,
  ) async {
    if (stored.deletedAt != null) return const Err(NotFoundFailure());
    final cooking = edited.cooking?.trim();
    final note = edited.note?.trim();
    final next = stored.copyWith(
      status: stored.unplanned ? ItemStatus.eaten : edited.status,
      quantity: edited.quantity,
      foodId: edited.foodId,
      cooking: cooking == null || cooking.isEmpty ? null : cooking,
      note: note == null || note.isEmpty ? null : note,
    );
    if (!_valid(next)) return const Err(InvalidDataFailure());
    return await _writeOne(PlanItemChange.update(next), next);
  }

  /// Soft-deletes [stored]; it can be restored for 30 days.
  Future<Result<MealPlanItem, Failure>> delete(MealPlanItem stored) =>
      _writeOne(PlanItemChange.delete(stored), stored);

  /// Undoes [delete] of [deleted] (the item as it was stored).
  Future<Result<MealPlanItem, Failure>> restore(MealPlanItem deleted) {
    if (deleted.deletedAt == null) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _writeOne(PlanItemChange.restore(deleted), deleted);
  }

  /// Adds [food] eaten outside the plan (Phát sinh): `unplanned`, `eaten`,
  /// `manual`. [NotFoundFailure] for a deleted food.
  Future<Result<MealPlanItem, Failure>> addUnplanned({
    required String profileId,
    required CalendarDay day,
    required MealType meal,
    required NutritionFood food,
    required double quantity,
  }) async {
    if (food.deletedAt != null) return const Err(NotFoundFailure());
    final item = _newItem(
      profileId: profileId,
      day: day,
      meal: meal,
      foodId: food.id,
      quantity: quantity,
      unplanned: true,
    );
    if (!_valid(item)) return const Err(InvalidDataFailure());
    return await _writeOne(PlanItemChange.create(item), item);
  }

  /// Plans every line for every person of [profileIds] on [day] in [meal]:
  /// one write of people times lines items, each open.
  Future<Result<List<MealPlanItem>, Failure>> addToPlan({
    required CalendarDay day,
    required MealType meal,
    required List<String> profileIds,
    required List<MealLine> lines,
  }) async {
    if (profileIds.isEmpty || lines.isEmpty) {
      return const Err(InvalidDataFailure());
    }
    if (lines.any((line) => line.food.deletedAt != null)) {
      return const Err(NotFoundFailure());
    }
    final items = [
      for (final line in lines)
        for (final profileId in profileIds)
          _newItem(
            profileId: profileId,
            day: day,
            meal: meal,
            foodId: line.food.id,
            quantity: line.quantity,
          ),
    ];
    if (!items.every(_valid)) return const Err(InvalidDataFailure());
    return await _writeMany([
      for (final item in items) PlanItemChange.create(item),
    ]);
  }

  /// Copies the planned items of [source] to [to] as open items (FR-75): the
  /// unplanned and the deleted ones are left out. [profileIds] and [meal]
  /// narrow the copy; `null` means everyone and the whole day. [source] holds
  /// the items of the day copied from. Nothing is written when nothing
  /// matches. Items whose food is deleted or not in [foods] are left out, and
  /// copying a day onto itself is [InvalidDataFailure].
  Future<Result<List<MealPlanItem>, Failure>> copyDay({
    required Iterable<MealPlanItem> source,
    required Map<String, NutritionFood> foods,
    required CalendarDay to,
    Set<String>? profileIds,
    MealType? meal,
  }) async {
    if (source.any((item) => item.occurredOn == to)) {
      return const Err(InvalidDataFailure());
    }
    final items = [
      for (final item in source)
        if (item.deletedAt == null &&
            foods.containsKey(item.foodId) &&
            foods[item.foodId]!.deletedAt == null &&
            !item.unplanned &&
            (profileIds == null || profileIds.contains(item.profileId)) &&
            (meal == null || item.meal == meal))
          _newItem(
            profileId: item.profileId,
            day: to,
            meal: item.meal,
            foodId: item.foodId,
            quantity: item.quantity,
            cooking: item.cooking,
            note: item.note,
            sortOrder: item.sortOrder,
          ),
    ];
    if (items.isEmpty) return const Ok([]);
    return await _writeMany([
      for (final item in items) PlanItemChange.create(item),
    ]);
  }

  MealPlanItem _newItem({
    required String profileId,
    required CalendarDay day,
    required MealType meal,
    required String foodId,
    required double quantity,
    bool unplanned = false,
    String? cooking,
    String? note,
    int? sortOrder,
  }) => MealPlanItem(
    id: newItemId(),
    profileId: profileId,
    occurredOn: day,
    meal: meal,
    foodId: foodId,
    quantity: quantity,
    // The writer stamps the time.
    editedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    status: unplanned ? ItemStatus.eaten : ItemStatus.open,
    unplanned: unplanned,
    cooking: cooking,
    note: note,
    sortOrder: sortOrder,
  );

  bool _valid(MealPlanItem item) =>
      mealQuantityValid(item.quantity) &&
      (item.cooking?.length ?? 0) <= mealCookingMaxLength &&
      (item.note?.length ?? 0) <= mealNoteMaxLength;

  Future<Result<MealPlanItem, Failure>> _writeOne(
    NutritionChange change,
    MealPlanItem item,
  ) async {
    final written = await writer.write([change]);
    return switch (written) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_stamped(value).firstOrNull ?? item),
    };
  }

  Future<Result<List<MealPlanItem>, Failure>> _writeMany(
    List<PlanItemChange> changes,
  ) async {
    final written = await writer.write(changes);
    return switch (written) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_stamped(value)),
    };
  }

  /// The items as the writer stamped them, in order.
  List<MealPlanItem> _stamped(List<NutritionBatch> batches) => [
    for (final batch in batches)
      for (final change in batch.changes)
        if (change is PlanItemChange) change.item,
  ];
}
