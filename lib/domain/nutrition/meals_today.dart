import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/nutrition/week_table.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The visible items of a household grouped by day (AD-35): built once per
/// change of the data, so a day switch only reads one list.
Map<CalendarDay, List<MealPlanItem>> itemsByDay(
  Iterable<MealPlanItem> visible,
) {
  final days = <CalendarDay, List<MealPlanItem>>{};
  for (final item in visible) {
    days.putIfAbsent(item.occurredOn, () => []).add(item);
  }
  return days;
}

/// One person's day on the Today tab (FR-75): the kcal and protein against
/// the target, the status, and the week so far.
@immutable
final class PersonIntake {
  /// Creates the intake.
  const new({
    required this.profileId,
    required this.isPlan,
    required this.kcal,
    required this.protein,
    required this.status,
    required this.dailyTarget,
    required this.proteinTarget,
    required this.weekNumber,
    required this.weekKcal,
    required this.weekTarget,
  });

  /// The profile.
  final String profileId;

  /// Whether the numbers are the plan (a day after today) rather than what
  /// was eaten.
  final bool isPlan;

  /// The kcal shown: the plan total for a future day, else the actual total.
  final double kcal;

  /// The protein shown, in grams, on the same basis as [kcal].
  final double protein;

  /// How the day went against the target.
  final DayStatus status;

  /// The ★ kcal target of a day.
  final double dailyTarget;

  /// The protein target of a day, in grams.
  final double proteinTarget;

  /// The plan week of the day, or `null` before the start day.
  final int? weekNumber;

  /// The kcal of the week as its row of the 7-week table shows it: the plan
  /// for a planned day, else what was eaten up to today.
  final double weekKcal;

  /// The kcal target of the week.
  final double weekTarget;

  @override
  bool operator ==(Object other) =>
      other is PersonIntake &&
      other.profileId == profileId &&
      other.isPlan == isPlan &&
      other.kcal == kcal &&
      other.protein == protein &&
      other.status == status &&
      other.dailyTarget == dailyTarget &&
      other.proteinTarget == proteinTarget &&
      other.weekNumber == weekNumber &&
      other.weekKcal == weekKcal &&
      other.weekTarget == weekTarget;

  @override
  int get hashCode => Object.hash(
    profileId,
    isPlan,
    kcal,
    protein,
    status,
    dailyTarget,
    proteinTarget,
    weekNumber,
    weekKcal,
    weekTarget,
  );

  @override
  String toString() => 'PersonIntake()';
}

/// The intake of [profile] on [day] (FR-75). [today] decides whether the day
/// is in the future, which shows the plan total instead of the actual one;
/// [byDay] is [itemsByDay] and [foods] holds deleted foods too.
PersonIntake personIntake({
  required Map<CalendarDay, List<MealPlanItem>> byDay,
  required Map<String, NutritionFood> foods,
  required NutritionProfile profile,
  required EnergyPlan plan,
  required CalendarDay day,
  required CalendarDay today,
}) {
  final isPlan = day.compareTo(today) > 0;
  final totals = dayTotals(byDay[day] ?? const [], foods, profile.id, day);
  final nutrients = isPlan ? totals.plan : totals.actual;
  final week = planWeekOf(profile, day);
  // The week line is the weekly table's row of the week, so both agree.
  final row = week == null
      ? null
      : weekTable(
          profile: profile,
          byDay: byDay,
          foods: foods,
          weights: const [],
          fromWeek: week.number,
          count: 1,
          today: today,
        ).rows.first;
  return PersonIntake(
    profileId: profile.id,
    isPlan: isPlan,
    kcal: nutrients.kcal,
    protein: nutrients.protein,
    status: dayStatus(nutrients.kcal, plan),
    dailyTarget: plan.dailyTarget,
    proteinTarget: plan.proteinG,
    weekNumber: week?.number,
    weekKcal: row == null ? 0 : (isPlan ? row.planKcal : row.actualKcal),
    weekTarget: plan.weeklyTarget,
  );
}

/// One person's part of a [MealRow].
@immutable
final class MealRowPart {
  /// Creates a part.
  const new({
    required this.itemId,
    required this.profileId,
    required this.quantity,
    required this.kcal,
    required this.status,
  });

  /// The item.
  final String itemId;

  /// The person it belongs to.
  final String profileId;

  /// The quantity in the unit of the food.
  final double quantity;

  /// The kcal of the item.
  final double kcal;

  /// Whether it was eaten.
  final ItemStatus status;

  @override
  bool operator ==(Object other) =>
      other is MealRowPart &&
      other.itemId == itemId &&
      other.profileId == profileId &&
      other.quantity == quantity &&
      other.kcal == kcal &&
      other.status == status;

  @override
  int get hashCode => Object.hash(itemId, profileId, quantity, kcal, status);

  @override
  String toString() => 'MealRowPart($itemId)';
}

/// One line of a meal: one item of a person, or the items of the same food
/// and cooking of several people (FR-75, Cả nhà).
@immutable
final class MealRow {
  /// Creates a row.
  const new({
    required this.foodId,
    required this.name,
    required this.unit,
    required this.cooking,
    required this.foodDeleted,
    required this.unplanned,
    required this.parts,
  });

  /// The food.
  final String foodId;

  /// The short name of the food (the name when there is none).
  final String name;

  /// The unit of the food.
  final String unit;

  /// How it is cooked, or `null`.
  final String? cooking;

  /// Whether the food is soft deleted: shown "(đã xoá)".
  final bool foodDeleted;

  /// Whether every part was added outside the plan.
  final bool unplanned;

  /// The people's items, in the order of the profiles.
  final List<MealRowPart> parts;

  /// The summed quantity.
  double get quantity => parts.fold(0, (sum, part) => sum + part.quantity);

  /// The summed kcal.
  double get kcal => parts.fold(0, (sum, part) => sum + part.kcal);

  /// How many people the row covers.
  int get people => parts.map((part) => part.profileId).toSet().length;

  /// The status of the row: that of every part when they agree, else open.
  ItemStatus get status {
    final first = parts.first.status;
    return parts.every((part) => part.status == first)
        ? first
        : ItemStatus.open;
  }

  @override
  bool operator ==(Object other) =>
      other is MealRow &&
      other.foodId == foodId &&
      other.name == name &&
      other.unit == unit &&
      other.cooking == cooking &&
      other.foodDeleted == foodDeleted &&
      other.unplanned == unplanned &&
      other.parts.length == parts.length &&
      Iterable<int>.generate(parts.length)
          .every((index) => other.parts[index] == parts[index]);

  @override
  int get hashCode => Object.hash(
    foodId,
    name,
    unit,
    cooking,
    foodDeleted,
    unplanned,
    Object.hashAll(parts),
  );

  @override
  String toString() => 'MealRow($foodId)';
}

/// The rows of one meal and their kcal.
@immutable
final class MealGroup {
  /// Creates a group.
  const new({required this.meal, required this.rows});

  /// The meal.
  final MealType meal;

  /// The rows, in plan order.
  final List<MealRow> rows;

  /// The kcal of the meal as the day counts it: skipped items are left out,
  /// as in the intake card.
  double get kcal => rows.fold(
    0,
    (sum, row) => row.parts
        .where((part) => part.status != ItemStatus.skipped)
        .fold(sum, (inner, part) => inner + part.kcal),
  );

  @override
  String toString() => 'MealGroup($meal)';
}

/// The four meals of [day] for [profileIds] (FR-75): one profile, or several
/// whose items of the same food and cooking in the same meal join into one
/// row. Every meal is there, empty or not. An item whose food is not known
/// is left out.
List<MealGroup> mealGroups({
  required Map<CalendarDay, List<MealPlanItem>> byDay,
  required Map<String, NutritionFood> foods,
  required List<String> profileIds,
  required CalendarDay day,
}) {
  final order = {for (final (index, id) in profileIds.indexed) id: index};
  final items = [
    for (final item in byDay[day] ?? const <MealPlanItem>[])
      if (order.containsKey(item.profileId) && foods.containsKey(item.foodId))
        item,
  ]..sort(_byPlanOrder(order));
  final groups = <MealType, Map<String, List<MealPlanItem>>>{
    for (final meal in MealType.values) meal: {},
  };
  for (final item in items) {
    final key = '${item.foodId}\u0000${_cooking(item)}';
    // A single profile keeps every item as its own row.
    final rowKey = profileIds.length == 1 ? '${item.id}|$key' : key;
    groups[item.meal]!.putIfAbsent(rowKey, () => []).add(item);
  }
  return [
    for (final meal in MealType.values)
      MealGroup(
        meal: meal,
        rows: [
          for (final rowItems in groups[meal]!.values)
            _row(rowItems, foods[rowItems.first.foodId]!),
        ],
      ),
  ];
}

String _cooking(MealPlanItem item) => (item.cooking ?? '').trim();

int Function(MealPlanItem, MealPlanItem) _byPlanOrder(Map<String, int> order) =>
    (a, b) {
      final bySort = (a.sortOrder ?? 1 << 30).compareTo(b.sortOrder ?? 1 << 30);
      if (bySort != 0) return bySort;
      final byProfile = order[a.profileId]!.compareTo(order[b.profileId]!);
      return byProfile != 0 ? byProfile : a.id.compareTo(b.id);
    };

MealRow _row(List<MealPlanItem> items, NutritionFood food) {
  final shortName = food.shortName?.trim() ?? '';
  final cooking = _cooking(items.first);
  return MealRow(
    foodId: food.id,
    name: shortName.isEmpty ? food.name : shortName,
    unit: food.unit,
    cooking: cooking.isEmpty ? null : cooking,
    foodDeleted: food.deletedAt != null,
    unplanned: items.every((item) => item.unplanned),
    parts: [
      for (final item in items)
        MealRowPart(
          itemId: item.id,
          profileId: item.profileId,
          quantity: item.quantity,
          kcal: itemNutrients(item, food).kcal,
          status: item.status,
        ),
    ],
  );
}

/// The meal to show next at [hour] (0 to 23): breakfast before 10:00, lunch
/// before 14:00, the snack before 17:00, else dinner (UX-DR530).
MealType nextMealAt(int hour) {
  if (hour < 10) return MealType.breakfast;
  if (hour < 14) return MealType.lunch;
  if (hour < 17) return MealType.snack;
  return MealType.dinner;
}
