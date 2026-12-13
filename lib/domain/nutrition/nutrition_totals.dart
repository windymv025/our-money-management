import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The unit name whose gram per unit is always 1 (FR-75).
const String gramUnit = 'g';

/// Weight, energy and macros of one item or a sum of items.
@immutable
final class Nutrients {
  /// Creates nutrients.
  const new({
    this.grams = 0,
    this.kcal = 0,
    this.protein = 0,
    this.carb = 0,
    this.fat = 0,
  });

  /// No nutrients.
  static const Nutrients zero = Nutrients();

  /// The weight, in grams.
  final double grams;

  /// The energy, in kcal.
  final double kcal;

  /// The protein, in grams.
  final double protein;

  /// The carbohydrate, in grams.
  final double carb;

  /// The fat, in grams.
  final double fat;

  /// These nutrients plus [other].
  Nutrients operator +(Nutrients other) => Nutrients(
    grams: grams + other.grams,
    kcal: kcal + other.kcal,
    protein: protein + other.protein,
    carb: carb + other.carb,
    fat: fat + other.fat,
  );

  @override
  bool operator ==(Object other) =>
      other is Nutrients &&
      other.grams == grams &&
      other.kcal == kcal &&
      other.protein == protein &&
      other.carb == carb &&
      other.fat == fat;

  @override
  int get hashCode => Object.hash(grams, kcal, protein, carb, fat);

  @override
  String toString() => 'Nutrients()';
}

/// The nutrients of [item], which points to [food] (FR-75): grams are the
/// quantity times the grams per unit (1 for the unit g); the rest is the
/// value per 100 g times grams over 100.
Nutrients itemNutrients(MealPlanItem item, NutritionFood food) {
  final perUnit = food.unit.trim().toLowerCase() == gramUnit
      ? 1.0
      : food.gramsPerUnit;
  final grams = item.quantity * perUnit;
  return Nutrients(
    grams: grams,
    kcal: food.kcalPer100g * grams / 100,
    protein: food.proteinPer100g * grams / 100,
    carb: food.carbPer100g * grams / 100,
    fat: food.fatPer100g * grams / 100,
  );
}

/// The items that count: live items of a live profile. An item of a deleted
/// or unknown profile is hidden, as the profile's delete hides its meals
/// (AD-35). An item of a deleted food stays.
List<MealPlanItem> visibleItems(
  Iterable<MealPlanItem> items,
  Iterable<NutritionProfile> profiles,
) {
  final live = {
    for (final profile in profiles)
      if (profile.deletedAt == null) profile.id,
  };
  return [
    for (final item in items)
      if (item.deletedAt == null && live.contains(item.profileId)) item,
  ];
}

/// The two totals of one day of one profile.
@immutable
final class DayTotals {
  /// Creates the totals.
  const new({required this.plan, required this.actual});

  /// Every live item except an unplanned one (FR-75).
  final Nutrients plan;

  /// Every live item except a skipped one (FR-75).
  final Nutrients actual;

  @override
  bool operator ==(Object other) =>
      other is DayTotals && other.plan == plan && other.actual == actual;

  @override
  int get hashCode => Object.hash(plan, actual);

  @override
  String toString() => 'DayTotals()';
}

/// The plan and actual totals of [profileId] on [day] (FR-75). A food that is
/// soft deleted still counts, so [foods] holds deleted foods too; an item
/// whose food is not in [foods] at all counts for nothing. The function does
/// not know the profiles: pass [items] through [visibleItems] first so the
/// meals of a deleted profile are left out.
DayTotals dayTotals(
  Iterable<MealPlanItem> items,
  Map<String, NutritionFood> foods,
  String profileId,
  CalendarDay day,
) {
  var plan = Nutrients.zero;
  var actual = Nutrients.zero;
  for (final item in items) {
    if (item.deletedAt != null ||
        item.profileId != profileId ||
        item.occurredOn != day) {
      continue;
    }
    final food = foods[item.foodId];
    if (food == null) continue;
    final nutrients = itemNutrients(item, food);
    if (!item.unplanned) plan += nutrients;
    if (item.status != ItemStatus.skipped) actual += nutrients;
  }
  return DayTotals(plan: plan, actual: actual);
}

/// How a day went against the target (FR-75).
enum DayStatus {
  /// Chưa có dữ liệu: nothing eaten.
  noData,

  /// Vượt TDEE.
  overTdee,

  /// Vượt mục tiêu.
  overTarget,

  /// Quá ít.
  tooLow,

  /// Đạt mục tiêu.
  onTarget,
}

/// The status of a day with [actualKcal], the first rule that is true
/// (FR-75): 0 is no data; over TDEE; over ★ plus the tolerance; under the
/// minimum; else on target.
DayStatus dayStatus(double actualKcal, EnergyPlan plan) {
  if (actualKcal == 0) return DayStatus.noData;
  if (actualKcal > plan.tdee) return DayStatus.overTdee;
  if (actualKcal > plan.dailyTarget * (1 + plan.tolerancePct / 100)) {
    return DayStatus.overTarget;
  }
  if (actualKcal < plan.minKcal) return DayStatus.tooLow;
  return DayStatus.onTarget;
}

/// The planned weight on [day], in kg (FR-77): the start weight minus the
/// deficit built so far (never more than the total) over 7700. Before the
/// start day it is the start weight.
double planWeightOn(
  EnergyPlan plan,
  NutritionProfile profile,
  CalendarDay day,
) {
  final elapsed = day.utcMidnight.difference(profile.planStartOn.utcMidnight);
  final days = elapsed.inDays > 0 ? elapsed.inDays : 0;
  final built = days * plan.appliedDeficit;
  final capped = built < plan.totalDeficit ? built : plan.totalDeficit;
  return profile.startWeightKg - capped / kcalPerKg;
}

/// One week of a plan: week [number] runs from [start] to [end].
@immutable
final class PlanWeek {
  /// Creates a plan week.
  const new({required this.number, required this.start, required this.end});

  /// The week number, 1 for the week of the start day.
  final int number;

  /// The first day: the start day plus `7 * (number - 1)`.
  final CalendarDay start;

  /// The last day: [start] plus 6 days.
  final CalendarDay end;

  @override
  bool operator ==(Object other) =>
      other is PlanWeek &&
      other.number == number &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(number, start, end);

  @override
  String toString() => 'PlanWeek($number)';
}

/// The plan week that holds [day] (FR-75), or `null` before the start day.
/// Week 1 starts on the plan start day.
PlanWeek? planWeekOf(NutritionProfile profile, CalendarDay day) {
  final elapsed = day.utcMidnight
      .difference(profile.planStartOn.utcMidnight)
      .inDays;
  if (elapsed < 0) return null;
  final index = elapsed ~/ 7;
  final start = profile.planStartOn.addDays(index * 7);
  return PlanWeek(number: index + 1, start: start, end: start.addDays(6));
}
